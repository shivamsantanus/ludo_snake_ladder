// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders every screen of the app to PNGs for UI review. NOT part of the
// normal suite (it lives outside test/, so a plain `flutter test` skips it).
//
// Run from the project root:
//   flutter test tool/screenshots
//
// Output: screenshots/light/*.png and screenshots/dark/*.png (git-ignored).
// Each run overwrites the previous images. Phone-sized surface (360x800 dp at
// 2x), real Roboto + Material Icons from the Flutter SDK so text renders
// properly. Scrolling pages also get a `*_full.png` tall capture.
//
// Ads never load in a test, so the banner slot shows whatever the app draws
// before an ad arrives.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/emotes.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/how_to_play_screen.dart';
import 'package:ludo_snake_ladder/screens/lobby_screen.dart';
import 'package:ludo_snake_ladder/screens/player_setup_screen.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/screens/splash_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

// ---------------------------------------------------------------------------
// Surface
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const Size _phone = Size(360, 800); // logical dp
const double _statusBar = 24; // dp
const double _gestureBar = 16; // dp

final _captureKey = GlobalKey();
final _navKey = GlobalKey<NavigatorState>();

const _players2 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
];

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

// ---------------------------------------------------------------------------
// Fonts: the test engine draws every glyph as a box unless real fonts load.
// ---------------------------------------------------------------------------

Directory _materialFontsDir() {
  final candidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final root?)
      '$root/bin/cache/artifacts/material_fonts',
  ];
  // flutter_tester runs from <flutter>/bin/cache/artifacts/engine/<platform>/.
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    dir = dir.parent;
  }
  for (final path in candidates) {
    final d = Directory(path);
    if (d.existsSync()) return d;
  }
  throw StateError('Could not find Flutter material_fonts. Tried:\n'
      '${candidates.join('\n')}');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  Future<ByteData> read(String name) async {
    final bytes = await File('${dir.path}/$name').readAsBytes();
    return ByteData.view(bytes.buffer);
  }

  // Styles with no fontFamily (the AppBar titleTextStyle, button textStyles,
  // board TextPainters) resolve to the HOST OS default family here, which the
  // test engine draws as boxes. On a phone they'd be Roboto, so register
  // Roboto under the desktop default names too.
  for (final family in [
    'Roboto',
    'Segoe UI', // Windows default
    '.AppleSystemUIFont', 'Helvetica', // macOS
    'sans-serif', 'Arial',
  ]) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('roboto-$w.ttf'));
    }
    await roboto.load();
  }

  final icons = FontLoader('MaterialIcons')
    ..addFont(read('materialicons-regular.otf'));
  await icons.load();
}

// ---------------------------------------------------------------------------
// Capture helpers
// ---------------------------------------------------------------------------

void _useSurface(WidgetTester tester, {double heightFactor = 1}) {
  tester.view.physicalSize =
      Size(_phone.width * _dpr, _phone.height * heightFactor * _dpr);
  tester.view.devicePixelRatio = _dpr;
  const pad = FakeViewPadding(top: _statusBar * _dpr, bottom: _gestureBar * _dpr);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  addTearDown(tester.view.reset);
}

/// The app as `main.dart` builds it: a [SettingsScope] (the game screens'
/// settings gear needs it) and the equipped [backdrop] in both themes.
Widget _app(ThemeMode mode, Widget home,
        {BackdropSkin backdrop = BackdropSkin.standard}) =>
    SettingsScope(
      settings: _settings(mode),
      child: RepaintBoundary(
        key: _captureKey,
        child: MaterialApp(
          navigatorKey: _navKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light, backdrop: backdrop),
          darkTheme: AppTheme.build(Brightness.dark, backdrop: backdrop),
          themeMode: mode,
          home: home,
        ),
      ),
    );

/// Bounded settle. Several screens run endless animations (the dice
/// countdown, token highlight spin, spinners), so pumpAndSettle would hang.
Future<void> _settle(WidgetTester tester, [int ms = 700]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Lets real async work finish: in-memory backend streams, prefs reads.
Future<void> _flushAsync(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await _settle(tester, 100);
}

Future<void> _snap(WidgetTester tester, ThemeMode mode, String name) async {
  final folder = mode == ThemeMode.dark ? 'dark' : 'light';
  await expectLater(
    find.byKey(_captureKey),
    matchesGoldenFile('../../screenshots/$folder/$name.png'),
  );
}

/// One screenshot = one test per theme. [build] returns the home widget; it
/// may do async setup first. [act] runs after the first settle (taps etc).
void shot(
  String name, {
  required Future<Widget> Function(WidgetTester tester, ThemeMode mode) build,
  Future<void> Function(WidgetTester tester)? act,
  bool alsoFull = false,
  int settleMs = 700,
  BackdropSkin backdrop = BackdropSkin.standard,
}) {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    final variants = <(String, double)>[
      (name, 1),
      if (alsoFull) ('${name}_full', 2.4),
    ];
    for (final (fileName, heightFactor) in variants) {
      testWidgets('$fileName (${mode.name})', (tester) async {
        // Real shadows, so elevation reads as it does on a phone.
        debugDisableShadows = false;
        try {
          _useSurface(tester, heightFactor: heightFactor);
          final home = await build(tester, mode);
          await tester.pumpWidget(_app(mode, home, backdrop: backdrop));
          await _flushAsync(tester);
          await _settle(tester, settleMs);
          if (act != null) await act(tester);
          await _snap(tester, mode, fileName);
          // Dispose the tree so game timers / controllers are cancelled.
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}

/// For screens that need a route underneath (back button, exit dialog).
Future<void> _pushOver(WidgetTester tester, Widget screen) async {
  _navKey.currentState!.push(MaterialPageRoute(builder: (_) => screen));
  await _settle(tester);
}

SettingsController _settings(ThemeMode mode) =>
    SettingsController(themeMode: mode);

Future<void> _prefs([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
}

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

LudoGame _ludoMidGame({Dice? dice}) {
  final game = LudoGame(_players4, dice: dice);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54; // home stretch
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.currentPlayerIndex = 0;
  game.lastRoll = 4;
  return game;
}

/// A seed whose first roll is [face], for shots that need a known roll.
int _seedForFirstRoll(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}

SnakeLadderGame _snlMidGame() {
  final game = SnakeLadderGame(_players4, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 81;
  game.lastRoll = 5;
  return game;
}

String _savedLudoJson() => jsonEncode(SavedGameEnvelope(
      gameType: GameStorage.ludo,
      players: _players4,
      game: _ludoMidGame().toJson(),
    ).toJson());

/// Fresh in-memory room: host Hana, guest Gus, one bot. Returns the backend
/// signed in as [as].
Future<(MemoryOnlineBackend, Room)> _room(
  WidgetTester tester, {
  required String gameType,
  String as = 'host',
  bool start = false,
}) async {
  late MemoryOnlineBackend backend;
  late Room room;
  await tester.runAsync(() async {
    backend = MemoryOnlineBackend(random: Random(3));
    backend.debugSignInAs('host');
    room = await backend.createRoom(gameType: gameType, hostName: 'Hana');
    backend.debugSignInAs('guest');
    await backend.joinRoom(code: room.code, name: 'Gus');
    backend.debugSignInAs('host');
    room = await backend.addBot(room.code);
    if (start) room = await backend.startMatch(room.code);
    backend.debugSignInAs(as);
  });
  addTearDown(() => tester.runAsync(backend.dispose));
  return (backend, room);
}

// ---------------------------------------------------------------------------
// Screens
// ---------------------------------------------------------------------------

void main() {
  // Always (re)write the PNGs instead of comparing against old ones.
  autoUpdateGoldenFiles = true;

  setUpAll(_loadFonts);
  setUp(() => _prefs());

  // --- Launch / home -------------------------------------------------------
  shot('01_splash',
      settleMs: 500,
      build: (t, mode) async => SplashScreen(settings: _settings(mode)));

  // Home plays a ~2.2 s opening animation on its first show; settle past it.
  // Reset the once-per-launch flag so every shot sees the same settled page.
  shot('02_home',
      settleMs: 2500,
      build: (t, mode) async {
        HomeScreen.debugResetIntro();
        return HomeScreen(settings: _settings(mode));
      });

  shot('03_home_resume_card', settleMs: 2500, build: (t, mode) async {
    await _prefs({'saved_game_v1': _savedLudoJson()});
    return HomeScreen(settings: _settings(mode));
  });

  // --- Setup / rules / settings --------------------------------------------
  shot('04_setup_ludo',
      build: (t, m) async => const PlayerSetupScreen(gameType: GameType.ludo));

  shot('04b_setup_ludo_4p',
      build: (t, m) async => const PlayerSetupScreen(gameType: GameType.ludo),
      act: (t) async {
        await t.tap(find.text('4'));
        await _settle(t);
      });

  shot('05_setup_snakes',
      build: (t, m) async =>
          const PlayerSetupScreen(gameType: GameType.snakeAndLadder));

  shot('06_how_to_play_ludo',
      alsoFull: true,
      build: (t, m) async => const HowToPlayScreen(gameType: GameType.ludo));

  shot('07_how_to_play_snakes',
      alsoFull: true,
      build: (t, m) async =>
          const HowToPlayScreen(gameType: GameType.snakeAndLadder));

  shot('08_settings',
      alsoFull: true,
      build: (t, mode) async => SettingsScreen(settings: _settings(mode)));

  // --- Ludo ----------------------------------------------------------------
  shot('10_ludo_2p_start',
      build: (t, m) async => const LudoScreen(players: _players2));

  shot('11_ludo_4p_start', build: (t, m) async {
    // Humans only, so no bot auto-rolls before the capture.
    final humans = _players4.map((p) => p.copyWith(isBot: false)).toList();
    return LudoScreen(players: humans);
  });

  shot('12_ludo_mid_game',
      build: (t, m) async =>
          LudoScreen(players: _players4, existingGame: _ludoMidGame()));

  shot('13_ludo_exit_dialog',
      build: (t, m) async => const Scaffold(),
      act: (t) async {
        await _pushOver(t, const LudoScreen(players: _players2));
        await t.tap(find.byTooltip('Back'));
        await _settle(t);
      });

  // F12: the states the redesign mockups showed (screenshots/mockups/final).
  shot('14_ludo_rolled_six', build: (t, m) async {
    final game = _ludoMidGame(dice: Dice(seed: _seedForFirstRoll(6)))
      ..lastRoll = 0;
    return LudoScreen(players: _players4, existingGame: game);
  }, act: (t) async {
    await t.tap(find.byKey(const ValueKey('dice-tap')));
    await t.pump(); // first frame starts the toss clock
    await t.pump(const Duration(milliseconds: 1000)); // toss + reveal
    await t.pump(const Duration(milliseconds: 500)); // lift + burst settle
  });

  shot('15_ludo_timer_running_out', build: (t, m) async {
    final humans = _players4.map((p) => p.copyWith(isBot: false)).toList();
    return LudoScreen(players: humans);
  }, act: (t) async {
    await t.pump(const Duration(milliseconds: 7700)); // ~1.5 s left of 10
  });

  shot('16_ludo_bot_turn', build: (t, m) async {
    final game = _ludoMidGame()
      ..currentPlayerIndex = 3 // Bot 4
      ..lastRoll = 0;
    return LudoScreen(players: _players4, existingGame: game);
  });

  // F17: the gear's popover (Music muted, like the approved mockup), a dark
  // backdrop that turns the panels dark in light mode, and "None".
  shot('17_ludo_settings_popover',
      build: (t, m) async =>
          LudoScreen(players: _players4, existingGame: _ludoMidGame()),
      act: (t) async {
        await t.tap(find.byKey(const ValueKey('game-header-settings')));
        await _settle(t, 400);
        await t.tap(find.byKey(const ValueKey('game-settings-music')));
        await _settle(t, 300);
      });

  shot('18_ludo_backdrop_walnut',
      backdrop: CosmeticCatalog.backdrop('bg-walnut').skin,
      build: (t, m) async =>
          LudoScreen(players: _players4, existingGame: _ludoMidGame()));

  shot('19_ludo_backdrop_none',
      backdrop: BackdropSkin.plain,
      build: (t, m) async =>
          LudoScreen(players: _players4, existingGame: _ludoMidGame()));

  // --- Snakes & Ladders ----------------------------------------------------
  shot('20_snakes_2p_start',
      build: (t, m) async => SnakeLadderScreen(
            players: _players2,
            existingGame:
                SnakeLadderGame(_players2, layout: BoardLayout.classic()),
          ));

  shot('21_snakes_mid_game',
      build: (t, m) async =>
          SnakeLadderScreen(players: _players4, existingGame: _snlMidGame()));

  // F19: Bot 4 reached 100 first; the rest play on.
  shot('22_snakes_places', build: (t, m) async {
    final game = _snlMidGame()..positions['p3'] = 100;
    game.finishOrder.add('p3');
    return SnakeLadderScreen(players: _players4, existingGame: game);
  });

  // --- Result --------------------------------------------------------------
  shot('30_result',
      settleMs: 1500,
      build: (t, m) async => Scaffold(
            body: GameResultView(
              winnerName: 'Asha',
              accent: AppColors.playerRed,
              standings: const [
                ResultStanding(
                    rank: 1,
                    name: 'Asha',
                    color: AppColors.playerRed,
                    detail: '4 / 4 home',
                    isWinner: true),
                ResultStanding(
                    rank: 2,
                    name: 'Ben',
                    color: AppColors.playerGreen,
                    detail: '3 / 4 home',
                    isWinner: false),
                ResultStanding(
                    rank: 3,
                    name: 'Chen',
                    color: AppColors.playerAmber,
                    detail: '1 / 4 home',
                    isWinner: false),
                ResultStanding(
                    rank: 4,
                    name: 'Bot 4',
                    color: AppColors.playerBlue,
                    detail: '0 / 4 home',
                    isWinner: false),
              ],
              onRematch: () {},
              onBackToMenu: () {},
            ),
          ));

  // --- Online --------------------------------------------------------------
  shot('40_online_lobby', alsoFull: true, build: (t, m) async {
    late MemoryOnlineBackend backend;
    await t.runAsync(() async {
      backend = MemoryOnlineBackend(random: Random(3));
      backend.debugSignInAs('host');
    });
    addTearDown(() => t.runAsync(backend.dispose));
    return OnlineLobbyScreen(backend: backend);
  });

  shot('41_room_host', alsoFull: true, build: (t, m) async {
    final (backend, room) = await _room(t, gameType: GameStorage.ludo);
    return RoomLobbyScreen(backend: backend, code: room.code);
  });

  shot('42_room_guest', build: (t, m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.ludo, as: 'guest');
    return RoomLobbyScreen(backend: backend, code: room.code);
  });

  shot('43_online_ludo', build: (t, m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.ludo, start: true);
    return LudoScreen(
      players: room.players,
      online: OnlineMatch(
          backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
    );
  });

  shot('44_online_snakes', build: (t, m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.snakeLadder, start: true);
    return SnakeLadderScreen(
      players: room.players,
      online: OnlineMatch(
          backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
    );
  });

  // F5: the host's result view (Gus and the bot dropped out, Hana won).
  shot('45_online_result_host', build: (t, m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.ludo, start: true);
    await t.runAsync(() async {
      for (final (seq, id) in [(0, 'p1'), (1, 'p2')]) {
        await backend.publishAction(
            room.code,
            MatchAction(
                seq: seq,
                playerId: id,
                type: MatchActionType.forfeit,
                value: 0));
      }
    });
    return LudoScreen(
      players: room.players,
      online: OnlineMatch(
          backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
    );
  });

  // F5: back in the same room after the host's rematch.
  shot('46_room_round2', alsoFull: true, build: (t, m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.ludo, start: true);
    await t.runAsync(() => backend.rematch(room.code, winner: 'Hana'));
    return RoomLobbyScreen(backend: backend, code: room.code);
  });

  // F5: quick emotes, as built. Gus (top-left) laughs, Hana says nice move.
  late MemoryOnlineBackend emoteBackend;
  late Room emoteRoom;
  Future<Widget> emoteBoard(WidgetTester t, ThemeMode m) async {
    final (backend, room) =
        await _room(t, gameType: GameStorage.ludo, start: true);
    emoteBackend = backend;
    emoteRoom = room;
    return LudoScreen(
      players: room.players,
      online: OnlineMatch(
          backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
    );
  }

  shot('47_online_emote_bubbles', build: emoteBoard, act: (t) async {
    await t.runAsync(() async {
      await emoteBackend.sendEmote(
          emoteRoom.code,
          const MatchEmote(
              uid: 'guest', playerId: 'p1', emote: Emote.laugh));
      await emoteBackend.sendEmote(
          emoteRoom.code,
          const MatchEmote(
              uid: 'host', playerId: 'p0', emote: Emote.niceMove));
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  });

  shot('48_online_emote_tray', build: emoteBoard, act: (t) async {
    await t.tap(find.byKey(const ValueKey('game-header-emote')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  });
}
