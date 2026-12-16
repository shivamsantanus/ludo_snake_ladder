// F3: sound and haptics on every game event, the volume settings, and the
// background music's play/pause rules.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/audio_service.dart';
import 'package:ludo_snake_ladder/core/game_event.dart';
import 'package:ludo_snake_ladder/core/haptics_service.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/music_service.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _two = [
  Player(id: 'a', name: 'A', color: Colors.red),
  Player(id: 'b', name: 'B', color: Colors.blue),
];

LudoGame _fastLudo() => LudoGame(_two)
  ..rollRevealDelay = Duration.zero
  ..stepDelay = Duration.zero
  ..enterDelay = Duration.zero
  ..homeLeapDelay = Duration.zero
  ..captureDelay = Duration.zero
  ..noMoveLinger = Duration.zero;

SnakeLadderGame _fastSnakes() =>
    SnakeLadderGame(_two, layout: BoardLayout.classic())
      ..diceSettle = Duration.zero
      ..stepDelay = Duration.zero
      ..ladderClimb = Duration.zero
      ..snakeSlide = Duration.zero
      ..noMoveLinger = Duration.zero;

Future<void> _roll(WidgetTester tester, LudoGame g, int face) async {
  g.rollDice(forceRoll: face);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// How long a 16-bit PCM WAV stays below 5% of its peak at the start.
double _leadInMs(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  final channels = data.getUint16(22, Endian.little);
  final rate = data.getUint32(24, Endian.little);
  var at = 12; // walk the chunks to "data"
  while (String.fromCharCodes(bytes, at, at + 4) != 'data') {
    at += 8 + data.getUint32(at + 4, Endian.little);
  }
  final length = data.getUint32(at + 4, Endian.little);
  final samples = [
    for (var i = at + 8; i + 1 < at + 8 + length; i += 2)
      data.getInt16(i, Endian.little).abs()
  ];
  final peak = samples.reduce((a, b) => a > b ? a : b);
  final first = samples.indexWhere((s) => s >= peak * 0.05);
  return first / channels / rate * 1000;
}

class _FakePort implements MusicPort {
  final calls = <String>[];

  @override
  Future<void> startLoop(String asset, double volume) async =>
      calls.add('start $asset $volume');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> setVolume(double volume) async => calls.add('volume $volume');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('every event is covered', () {
    test('each GameEvent has a sound clip whose file is bundled', () {
      for (final e in GameEvent.values) {
        final clip = AudioService.clips[e];
        expect(clip, isNotNull, reason: '$e has no clip');
        expect(File('assets/${clip!.asset}').existsSync(), isTrue,
            reason: '${clip.asset} is missing');
        expect(clip.gain, inInclusiveRange(0, 1));
      }
      expect(File('assets/${MusicService.asset}').existsSync(), isTrue);
    });

    test('each GameEvent has a buzz', () {
      for (final e in GameEvent.values) {
        final p = HapticsService.patterns[e];
        expect(p, isNotNull, reason: '$e has no haptic pattern');
        expect(p!.pattern.length.isEven, isTrue,
            reason: 'patterns alternate wait/on');
      }
    });

    test('a place has its own clip, not the win fanfare', () {
      expect(AudioService.clips[GameEvent.placed]!.asset,
          isNot(AudioService.clips[GameEvent.win]!.asset));
    });

    test('only the dramatic moments are turning points', () {
      expect(
          GameEvent.values.where((e) => e.turningPoint),
          unorderedEquals([
            GameEvent.capture,
            GameEvent.snakeBite,
            GameEvent.ladderClimb,
            GameEvent.win,
            GameEvent.placed,
          ]));
    });
  });

  group('Ludo emits', () {
    testWidgets('a roll and the leap out of the yard', (tester) async {
      final g = _fastLudo();
      final events = <GameEvent>[];
      final sub = g.events.listen(events.add);

      await _roll(tester, g, 6); // four yard tokens: a choice
      expect(events, [GameEvent.diceRoll]);
      g.selectToken(g.movableTokens.first);
      await tester.pump(const Duration(seconds: 1));
      expect(events, [GameEvent.diceRoll, GameEvent.tokenOut]);
      unawaited(sub.cancel());
    });

    testWidgets('one step per cell walked', (tester) async {
      final g = _fastLudo();
      g.tokens['a']![0].steps = 5;
      final events = <GameEvent>[];
      final sub = g.events.listen(events.add);

      await _roll(tester, g, 3); // the only token out moves by itself
      expect(events, [
        GameEvent.diceRoll,
        GameEvent.step,
        GameEvent.step,
        GameEvent.step,
      ]);
      unawaited(sub.cancel());
    });

    testWidgets('the leap home is tokenHome, not a step', (tester) async {
      final g = _fastLudo();
      g.tokens['a']![0].steps = totalStepsToFinish - 2;
      final events = <GameEvent>[];
      final sub = g.events.listen(events.add);

      await _roll(tester, g, 2);
      expect(g.tokens['a']![0].isHome, isTrue);
      expect(events,
          [GameEvent.diceRoll, GameEvent.step, GameEvent.tokenHome]);
      unawaited(sub.cancel());
    });
  });

  // Device-found: the capture sound came about a second late, because the
  // event waited out the knock-out flight and the clip began with silence.
  group('the capture sound is on time', () {
    testWidgets('it fires as the hit lands, not after the knock-out',
        (tester) async {
      final g = _fastLudo()..captureDelay = const Duration(milliseconds: 720);
      final a = g.tokens['a']![0]..steps = 2;
      final b = g.tokens['b']![0];
      // Put b's token three cells ahead of a's, on an unsafe cell.
      a.steps = 5;
      final target = a.sharedIndex;
      a.steps = 2;
      b.steps = [for (var s = 1; s < 52; s++) s].firstWhere((s) {
        b.steps = s;
        return b.sharedIndex == target;
      });
      final events = <GameEvent>[];
      final sub = g.events.listen(events.add);

      g.rollDice(forceRoll: 3);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(b.isInYard, isTrue, reason: 'the hit has landed');
      expect(g.isAnimating, isTrue, reason: 'still flying home');
      expect(events.last, GameEvent.capture);

      await tester.pump(const Duration(seconds: 1));
      expect(events.where((e) => e == GameEvent.capture), hasLength(1));
      unawaited(sub.cancel());
    });

    test('quick clips start within 20 ms (no silent lead-in)', () {
      for (final clip in AudioService.clips.values.where((c) => c.quick)) {
        expect(_leadInMs('assets/${clip.asset}'), lessThan(20),
            reason: '${clip.asset} starts with silence');
      }
      expect(AudioService.clips[GameEvent.capture]!.quick, isTrue);
    });
  });

  group('Snakes & Ladders emits', () {
    test('a roll of 1 out of the start house is tokenOut', () async {
      final g = _fastSnakes();
      final events = <GameEvent>[];
      g.events.listen(events.add);

      await g.rollAndMove(forceRoll: 1); // square 1 holds a ladder to 38
      await Future<void>.delayed(Duration.zero);
      expect(events, [
        GameEvent.diceRoll,
        GameEvent.tokenOut,
        GameEvent.ladderClimb,
      ]);
    });

    test('a roll that cannot move is the roll alone', () async {
      final g = _fastSnakes();
      final events = <GameEvent>[];
      g.events.listen(events.add);

      await g.rollAndMove(forceRoll: 4); // still in the start house
      await Future<void>.delayed(Duration.zero);
      expect(events, [GameEvent.diceRoll]);
    });
  });

  group('volume settings', () {
    test('default to full effects and half music, kept to 0–1', () {
      final s = SettingsController();
      expect(s.soundVolume, SettingsController.defaultSoundVolume);
      expect(s.musicVolume, SettingsController.defaultMusicVolume);
      s.setSoundVolume(1.7);
      s.setMusicVolume(-3);
      expect(s.soundVolume, 1.0);
      expect(s.musicVolume, 0.0);
      s.setMusicVolume(double.nan);
      expect(s.musicVolume, 0.0, reason: 'NaN is ignored');
    });

    test('survive a reload; broken saved values fall back', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SettingsController.load();
      first.setSoundVolume(0.3);
      first.setMusicVolume(0.8);
      await first.pendingSave;
      final second = await SettingsController.load();
      expect(second.soundVolume, 0.3);
      expect(second.musicVolume, 0.8);

      SharedPreferences.setMockInitialValues({
        SettingsController.soundVolumeKey: -4.0,
        SettingsController.musicVolumeKey: 'loud',
        SettingsController.soundKey: false,
      });
      final third = await SettingsController.load();
      expect(third.soundVolume, 0.0, reason: 'clamped');
      expect(third.musicVolume, SettingsController.defaultMusicVolume,
          reason: 'not a number: the default');
      expect(third.soundEnabled, isFalse,
          reason: 'a bad volume does not reset the other settings');
    });

    testWidgets('Settings shows a slider under each switch that is on',
        (tester) async {
      final settings = SettingsController();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: SettingsScreen(settings: settings),
      ));
      await tester.scrollUntilVisible(find.text('Vibration'), 200);
      // Built by the lazy list (the rows sit just above the fold here).
      Finder row(String key) =>
          find.byKey(ValueKey(key), skipOffstage: false);
      expect(row('sound-volume'), findsOneWidget);
      expect(row('music-volume'), findsOneWidget);

      settings.setMusicEnabled(false);
      await tester.pump();
      expect(row('music-volume'), findsNothing);
      expect(row('sound-volume'), findsOneWidget);

      // Dragging the effects slider to the far left saves 0 on release.
      await tester.ensureVisible(row('sound-volume'));
      await tester.pumpAndSettle();
      final slider = find.descendant(
          of: row('sound-volume'), matching: find.byType(Slider));
      await tester.drag(slider, const Offset(-600, 0));
      await tester.pump();
      expect(settings.soundVolume, 0.0);
    });
  });

  group('music', () {
    late _FakePort port;
    late SettingsController settings;
    late MusicService music;

    setUp(() {
      port = _FakePort();
      settings = SettingsController();
      music = MusicService.withPort(port)..configure(settings);
    });

    test('plays only while a game screen is open', () async {
      await music.settled;
      expect(port.calls, isEmpty, reason: 'silent on home and settings');

      music.enterGame();
      await music.settled;
      expect(port.calls, ['start ${MusicService.asset} 0.5']);
      expect(music.isPlaying, isTrue);

      music.leaveGame();
      await music.settled;
      expect(port.calls.last, 'pause');

      music.enterGame();
      await music.settled;
      expect(port.calls.last, 'resume', reason: 'the loop carries on');
    });

    test('follows the Music switch and the volume', () async {
      music.enterGame();
      await music.settled;
      settings.setMusicEnabled(false);
      await music.settled;
      expect(music.isPlaying, isFalse);
      expect(port.calls.last, 'pause');

      settings.setMusicEnabled(true);
      settings.setMusicVolume(0.2);
      await music.settled;
      expect(port.calls, contains('volume 0.2'));
      expect(port.calls.last, 'resume');

      settings.setMusicVolume(0);
      await music.settled;
      expect(music.isPlaying, isFalse, reason: 'volume 0 pauses it');
    });

    test('pauses in the background and resumes in front', () async {
      music.enterGame();
      await music.settled;

      music.didChangeAppLifecycleState(AppLifecycleState.inactive);
      await music.settled;
      expect(music.isPlaying, isTrue, reason: 'a shade over the app');

      music.didChangeAppLifecycleState(AppLifecycleState.paused);
      await music.settled;
      expect(music.isPlaying, isFalse);
      expect(port.calls.last, 'pause');

      music.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await music.settled;
      expect(music.isPlaying, isTrue);
      expect(port.calls.last, 'resume');
    });

    test('a second game screen keeps it going until both close', () async {
      music.enterGame();
      music.enterGame();
      music.leaveGame();
      await music.settled;
      expect(music.isPlaying, isTrue);
      music.leaveGame();
      await music.settled;
      expect(music.isPlaying, isFalse);
    });

    test('never touches a player before it is configured', () async {
      final idle = _FakePort();
      final unconfigured = MusicService.withPort(idle)..enterGame();
      await unconfigured.settled;
      expect(idle.calls, isEmpty);
    });
  });
}
