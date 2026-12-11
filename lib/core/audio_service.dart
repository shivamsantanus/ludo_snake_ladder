import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'game_event.dart';
import 'settings_controller.dart';

/// Plays a short sound effect for each [GameEvent], honouring the user's
/// "Sound effects" toggle in [SettingsController].
///
/// This is the *only* place that knows audio exists — games emit [GameEvent]s,
/// screens forward them here. Missing or failing clips are swallowed so a
/// dropped-in file (or a not-yet-added one) can never crash the game; the app
/// simply stays silent for that event.
///
/// A single [AudioService.instance] is [configure]d once in `main`. It keeps a
/// small pool of players so overlapping effects (e.g. a capture followed by a
/// win) don't cut each other off.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  /// Event -> asset path (relative to the `assets/` bundle root; audioplayers
  /// prepends `assets/`). Drop matching files into `assets/audio/` and they
  /// play automatically — no code change needed.
  static const Map<GameEvent, String> _assets = {
    GameEvent.capture: 'audio/capture.wav',
    GameEvent.snakeBite: 'audio/snake.wav',
    GameEvent.ladderClimb: 'audio/ladder.wav',
    GameEvent.win: 'audio/win.wav',
    // A place mid-match: the same fanfare as a win (the medal celebration).
    GameEvent.placed: 'audio/win.wav',
  };

  static const int _poolSize = 4;

  SettingsController? _settings;
  final List<AudioPlayer> _pool = [];
  int _next = 0;

  /// A dedicated player for *sustained* effects (the snake/ladder "whoosh")
  /// that we start and later stop on our own schedule. Kept out of the
  /// round-robin [_pool] so stopping it can't cut another effect short.
  AudioPlayer? _slidePlayer;
  Timer? _slideStop;

  /// Wire up the settings source and warm the player pool. Safe to call once.
  void configure(SettingsController settings) {
    _settings = settings;
    if (_pool.isEmpty) {
      for (var i = 0; i < _poolSize; i++) {
        _pool.add(AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      }
    }
    _slidePlayer ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
  }

  /// Play the clip mapped to [event], if sound is enabled and a clip exists.
  /// Round-robins across the pool so concurrent effects overlap instead of
  /// interrupting one another.
  Future<void> play(GameEvent event) async {
    if (_settings?.soundEnabled != true) return;
    final asset = _assets[event];
    if (asset == null || _pool.isEmpty) return;

    final player = _pool[_next];
    _next = (_next + 1) % _pool.length;

    // Restarting a fresh, never-played pooled player can throw on some
    // platforms; that must not stop us from playing. Keep it out of the play
    // try so a stop() failure can't suppress the sound.
    try {
      await player.stop();
    } catch (_) {}

    try {
      await player.play(AssetSource(asset));
    } catch (e) {
      // A missing/unsupported clip must never interrupt play. Stay silent in
      // release; surface the real reason in debug so it's diagnosable.
      if (kDebugMode) {
        debugPrint('AudioService: failed to play "$asset" for $event: $e');
      }
    }
  }

  /// Play [event]'s clip as a *sustained* "whoosh" that runs for [slide] — the
  /// on-screen slide/climb time — then fades out, so a long snake gives a longer
  /// whoosh than a short one and the sound lands with the token. Uses the
  /// dedicated [_slidePlayer] so stopping it on arrival never clips other SFX.
  Future<void> playSlide(GameEvent event, Duration slide) async {
    if (_settings?.soundEnabled != true) return;
    final asset = _assets[event];
    final player = _slidePlayer;
    if (asset == null || player == null) return;

    _slideStop?.cancel();
    try {
      await player.stop();
      await player.setVolume(1);
    } catch (_) {}

    try {
      await player.play(AssetSource(asset));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AudioService: failed to play slide "$asset" for $event: $e');
      }
      return;
    }

    // When the token lands, fade the whoosh out over a few quick steps so it
    // stops cleanly instead of clicking.
    _slideStop = Timer(slide, _fadeOutSlide);
  }

  Future<void> _fadeOutSlide() async {
    final player = _slidePlayer;
    if (player == null) return;
    try {
      for (final v in const [0.6, 0.35, 0.15]) {
        await player.setVolume(v);
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      await player.stop();
      await player.setVolume(1);
    } catch (_) {}
  }

  Future<void> dispose() async {
    _slideStop?.cancel();
    for (final p in _pool) {
      await p.dispose();
    }
    _pool.clear();
    _next = 0;
    await _slidePlayer?.dispose();
    _slidePlayer = null;
  }
}
