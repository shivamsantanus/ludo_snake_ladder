import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'settings_controller.dart';

/// What [MusicService] needs from a player: start a looping track, pause,
/// resume, set the volume. The app uses [AudioplayersMusicPort]; tests pass
/// a fake.
abstract class MusicPort {
  Future<void> startLoop(String asset, double volume);
  Future<void> pause();
  Future<void> resume();
  Future<void> setVolume(double volume);
}

/// The background music (F3): one looping track while a game screen is open.
///
/// It plays when all of these hold: music is on (`settings.music`), at least
/// one game screen has [enterGame] without [leaveGame], and the app is in the
/// foreground. Anything else pauses it, and the loop picks up where it was.
/// The volume follows `settings.musicVolume`; 0 pauses it as well.
///
/// The game screens call [enterGame] / [leaveGame]; `main` calls [configure].
/// Before [configure] (widget tests) it does nothing and touches no plugin.
class MusicService with WidgetsBindingObserver {
  MusicService._(this._makePort);

  static final MusicService instance =
      MusicService._(() => AudioplayersMusicPort());

  /// A service with its own [port], for tests.
  @visibleForTesting
  factory MusicService.withPort(MusicPort port) => MusicService._(() => port);

  /// The track, relative to the `assets/` root. Made by
  /// `tool/audio/make_sounds.py`; replace the file to change the music.
  static const asset = 'audio/music.mp3';

  final MusicPort Function() _makePort;
  MusicPort? _port;
  SettingsController? _settings;
  int _games = 0;
  bool _foreground = true;

  /// What the player is doing now: never started, playing, or paused.
  _State _state = _State.idle;
  double? _volume;

  /// Applies one change at a time, so a quick enter/leave/toggle can't
  /// interleave plugin calls.
  Future<void> _queue = Future.value();

  void configure(SettingsController settings) {
    _settings?.removeListener(_update);
    _settings = settings;
    settings.addListener(_update);
    WidgetsBinding.instance.addObserver(this);
    _update();
  }

  /// A game screen opened. Counted, so a screen opening over another (a
  /// rematch route) keeps it going.
  void enterGame() {
    _games++;
    _update();
  }

  /// A game screen closed.
  void leaveGame() {
    if (_games > 0) _games--;
    _update();
  }

  /// Whether the music should be audible right now.
  bool get shouldPlay {
    final s = _settings;
    return s != null &&
        s.musicEnabled &&
        s.musicVolume > 0 &&
        _games > 0 &&
        _foreground;
  }

  @visibleForTesting
  bool get isPlaying => _state == _State.playing;

  /// Lets a test wait until queued changes reach the port.
  @visibleForTesting
  Future<void> get settled => _queue;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = switch (state) {
      AppLifecycleState.paused ||
      AppLifecycleState.hidden ||
      AppLifecycleState.detached =>
        false,
      AppLifecycleState.resumed => true,
      // A dialog or the notification shade over the app: keep playing.
      AppLifecycleState.inactive => _foreground,
    };
    if (fg == _foreground) return;
    _foreground = fg;
    _update();
  }

  void _update() {
    if (_settings == null) return;
    _queue = _queue.then((_) => _apply()).catchError((Object e) {
      if (kDebugMode) debugPrint('MusicService: $e');
    });
  }

  Future<void> _apply() async {
    final want = shouldPlay;
    final volume = (_settings?.musicVolume ?? 0).clamp(0.0, 1.0).toDouble();
    if (!want) {
      if (_state == _State.playing) {
        _state = _State.paused;
        await _port!.pause();
      }
      return;
    }
    final port = _port ??= _makePort();
    switch (_state) {
      case _State.idle:
        _state = _State.playing;
        _volume = volume;
        await port.startLoop(asset, volume);
      case _State.paused:
        _state = _State.playing;
        if (_volume != volume) {
          _volume = volume;
          await port.setVolume(volume);
        }
        await port.resume();
      case _State.playing:
        if (_volume != volume) {
          _volume = volume;
          await port.setVolume(volume);
        }
    }
  }
}

enum _State { idle, playing, paused }

/// [MusicPort] on an `audioplayers` player set to loop.
class AudioplayersMusicPort implements MusicPort {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> startLoop(String asset, double volume) async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource(asset), volume: volume);
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
}
