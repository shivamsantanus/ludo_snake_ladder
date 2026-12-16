import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'game_event.dart';
import 'settings_controller.dart';

/// One sound effect: its asset and how loud it plays relative to the others.
@immutable
class SfxClip {
  /// Path relative to the `assets/` bundle root (audioplayers prepends
  /// `assets/`).
  final String asset;

  /// This clip's level (0–1), multiplied by the user's effects volume. Keeps
  /// the per-hop tick quiet next to a capture.
  final double gain;

  /// Short clips that must land on the beat (a hop, the roll, a capture's
  /// hit) play through Android's SoundPool (`PlayerMode.lowLatency`), which
  /// starts at once; the regular player prepares the file on every play and
  /// lags.
  final bool quick;

  const SfxClip(this.asset, {this.gain = 1, this.quick = false});
}

/// Plays a short sound effect for each [GameEvent], honouring the user's
/// "Sound effects" toggle and volume in [SettingsController].
///
/// This is the *only* place that knows sound effects exist — games emit
/// [GameEvent]s, screens forward them here. Missing or failing clips are
/// swallowed so a dropped-in file (or a not-yet-added one) can never crash
/// the game; the app simply stays silent for that event.
///
/// A single [AudioService.instance] is [configure]d once in `main`. It keeps
/// two small pools of players so overlapping effects (a hop and a capture, a
/// capture and a win) don't cut each other off.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  /// Event -> clip. Drop a file of the same name into `assets/audio/` to
  /// replace one. `tool/audio/make_sounds.py` makes the F3 clips.
  static const Map<GameEvent, SfxClip> clips = {
    GameEvent.diceRoll: SfxClip('audio/roll.wav', gain: 0.8, quick: true),
    GameEvent.step: SfxClip('audio/step.wav', gain: 0.45, quick: true),
    GameEvent.tokenOut: SfxClip('audio/token_out.wav', gain: 0.8, quick: true),
    GameEvent.tokenHome: SfxClip('audio/token_home.wav', quick: true),
    GameEvent.bonusRoll: SfxClip('audio/bonus.wav', gain: 0.85, quick: true),
    GameEvent.capture: SfxClip('audio/capture.wav', quick: true),
    GameEvent.snakeBite: SfxClip('audio/snake.wav'),
    GameEvent.ladderClimb: SfxClip('audio/ladder.wav'),
    GameEvent.win: SfxClip('audio/win.wav'),
    // A place mid-match (the medal): a smaller fanfare than the win.
    GameEvent.placed: SfxClip('audio/placed.wav'),
  };

  static const int _poolSize = 4;
  static const int _quickPoolSize = 3;

  SettingsController? _settings;
  final List<AudioPlayer> _pool = [];
  final List<AudioPlayer> _quickPool = [];
  int _next = 0;
  int _nextQuick = 0;

  /// A dedicated player for *sustained* effects (the snake/ladder "whoosh")
  /// that we start and later stop on our own schedule. Kept out of the
  /// round-robin [_pool] so stopping it can't cut another effect short.
  AudioPlayer? _slidePlayer;
  Timer? _slideStop;

  /// Wire up the settings source and warm the player pools. Safe to call once.
  void configure(SettingsController settings) {
    _settings = settings;
    // Effects (and the music) mix with each other and with other apps. The
    // plugin's default asks Android for exclusive audio focus on every play,
    // which would pause the background music at each hop.
    unawaited(_quietly(() => AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build())));
    if (_pool.isEmpty) {
      for (var i = 0; i < _poolSize; i++) {
        _pool.add(AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      }
      for (var i = 0; i < _quickPoolSize; i++) {
        final p = AudioPlayer();
        unawaited(_quietly(() async {
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
        }));
        _quickPool.add(p);
      }
    }
    _slidePlayer ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    // Copy the quick clips out of the bundle now, so the first hop of the
    // first match isn't the one that waits for it.
    unawaited(_quietly(() => AudioCache.instance.loadAll([
          for (final c in clips.values)
            if (c.quick) c.asset
        ])));
  }

  /// The effective volume for [clip] right now.
  double _volumeFor(SfxClip clip) =>
      (clip.gain * (_settings?.soundVolume ?? 1)).clamp(0.0, 1.0).toDouble();

  bool get _audible =>
      _settings?.soundEnabled == true && (_settings?.soundVolume ?? 0) > 0;

  /// Play the clip mapped to [event], if sound is enabled and a clip exists.
  /// Round-robins across a pool so concurrent effects overlap instead of
  /// interrupting one another.
  Future<void> play(GameEvent event) async {
    if (!_audible) return;
    final clip = clips[event];
    if (clip == null) return;
    final pool = clip.quick ? _quickPool : _pool;
    if (pool.isEmpty) return;

    final AudioPlayer player;
    if (clip.quick) {
      player = pool[_nextQuick];
      _nextQuick = (_nextQuick + 1) % pool.length;
    } else {
      player = pool[_next];
      _next = (_next + 1) % pool.length;
    }

    // Restarting a fresh, never-played pooled player can throw on some
    // platforms; that must not stop us from playing. Keep it out of the play
    // try so a stop() failure can't suppress the sound.
    try {
      await player.stop();
    } catch (_) {}

    try {
      await player.play(AssetSource(clip.asset), volume: _volumeFor(clip));
    } catch (e) {
      // A missing/unsupported clip must never interrupt play. Stay silent in
      // release; surface the real reason in debug so it's diagnosable.
      if (kDebugMode) {
        debugPrint('AudioService: failed to play "${clip.asset}" for $event: $e');
      }
    }
  }

  /// Play [event]'s clip as a *sustained* "whoosh" that runs for [slide] — the
  /// on-screen slide/climb time — then fades out, so a long snake gives a longer
  /// whoosh than a short one and the sound lands with the token. Uses the
  /// dedicated [_slidePlayer] so stopping it on arrival never clips other SFX.
  Future<void> playSlide(GameEvent event, Duration slide) async {
    if (!_audible) return;
    final clip = clips[event];
    final player = _slidePlayer;
    if (clip == null || player == null) return;
    final volume = _volumeFor(clip);

    _slideStop?.cancel();
    try {
      await player.stop();
    } catch (_) {}

    try {
      await player.play(AssetSource(clip.asset), volume: volume);
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
            'AudioService: failed to play slide "${clip.asset}" for $event: $e');
      }
      return;
    }

    // When the token lands, fade the whoosh out over a few quick steps so it
    // stops cleanly instead of clicking.
    _slideStop = Timer(slide, () => _fadeOutSlide(volume));
  }

  Future<void> _fadeOutSlide(double volume) async {
    final player = _slidePlayer;
    if (player == null) return;
    try {
      for (final v in const [0.6, 0.35, 0.15]) {
        await player.setVolume(v * volume);
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      await player.stop();
    } catch (_) {}
  }

  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (kDebugMode) debugPrint('AudioService: setup step failed: $e');
    }
  }

  Future<void> dispose() async {
    _slideStop?.cancel();
    for (final p in [..._pool, ..._quickPool]) {
      await p.dispose();
    }
    _pool.clear();
    _quickPool.clear();
    _next = 0;
    _nextQuick = 0;
    await _slidePlayer?.dispose();
    _slidePlayer = null;
  }
}
