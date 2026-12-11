import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/core/screen_awake.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

late MemoryOnlineBackend backend;
late Room room;

Future<void> _startRoom(String gameType) async {
  backend = MemoryOnlineBackend(random: Random(5));
  backend.debugSignInAs('host');
  room = await backend.createRoom(gameType: gameType, hostName: 'Hana');
  backend.debugSignInAs('guest');
  await backend.joinRoom(code: room.code, name: 'Gus');
  backend.debugSignInAs('host');
  room = await backend.startMatch(room.code);
}

OnlineMatch _as(String uid) =>
    OnlineMatch(backend: backend, room: room, uid: uid, dice: Dice(seed: 2));

DiceWidget _die(WidgetTester tester) =>
    tester.widget<DiceWidget>(find.byType(DiceWidget));

Future<List<MatchAction>> _log() async {
  final actions = <MatchAction>[];
  final sub = backend.watchActions(room.code).listen(actions.add);
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return actions;
}

void main() {
  tearDown(() => backend.dispose());

  // R1 two-phone pass: the host's screen timed out during long autoplay.
  testWidgets('an online board keeps the screen on until it closes',
      (tester) async {
    final calls = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ScreenAwake.channel, (call) async {
      calls.add('${call.method}:${call.arguments}');
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(ScreenAwake.channel, null));

    await tester.runAsync(() => _startRoom(GameStorage.ludo));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('guest')),
    ));
    await tester.pump();
    expect(calls, ['keepOn:true']);

    await tester.pumpWidget(const SizedBox());
    expect(calls, ['keepOn:true', 'keepOn:false']);

    // A hotseat game leaves the screen timeout alone.
    calls.clear();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players),
    ));
    await tester.pumpWidget(const SizedBox());
    expect(calls, isEmpty);
  });

  testWidgets("a guest's die is locked on the host's turn", (tester) async {
    await tester.runAsync(() => _startRoom(GameStorage.ludo));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('guest')),
    ));
    await tester.pump();

    expect(_die(tester).onRoll, isNull);
    expect(_die(tester).rollSignal, 0);
  });

  testWidgets("a host's tap goes through the shared action log",
      (tester) async {
    await tester.runAsync(() => _startRoom(GameStorage.ludo));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('host')),
    ));
    await tester.pump();
    expect(_die(tester).onRoll, isNotNull);

    await tester.tap(find.byKey(const ValueKey('dice-tap')));
    await tester.pump();
    // Locked while the roll is in flight / being played out.
    expect(_die(tester).onRoll, isNull);

    final log = await tester.runAsync(_log);
    expect(log, hasLength(1));
    expect(log!.single.type, MatchActionType.roll);
    expect(log.single.playerId, 'p0');

    // Let the engine finish the move (reveal + steps / no-move linger) so no
    // timers are left pending; well under the 5s auto-roll window.
    await tester.pump(const Duration(seconds: 3));
    expect(_die(tester).rollSignal, 1);
  });

  testWidgets('an online board seeds Snakes & Ladders from the room',
      (tester) async {
    await tester.runAsync(() => _startRoom(GameStorage.snakeLadder));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SnakeLadderScreen(players: room.players, online: _as('guest')),
    ));
    await tester.pump();
    expect(_die(tester).onRoll, isNull);

    final drawn =
        tester.widget<SnakeLadderBoardView>(find.byType(SnakeLadderBoardView));
    final expected =
        SnakeLadderGame(room.players, rng: Random(room.matchSeed));
    expect(drawn.snakes, expected.snakes);
    expect(drawn.ladders, expected.ladders);
    expected.dispose();
  });

  testWidgets('a guest sees who the match is waiting on', (tester) async {
    await tester.runAsync(() => _startRoom(GameStorage.ludo));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('guest')),
    ));
    await tester.pump();
    expect(find.text('Waiting for Hana…'), findsOneWidget);
  });

  testWidgets('the host closing the room ends the board for a guest',
      (tester) async {
    await tester.runAsync(() => _startRoom(GameStorage.snakeLadder));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SnakeLadderScreen(players: room.players, online: _as('guest')),
    ));
    await tester.pump();

    backend.debugSignInAs('host');
    await tester.runAsync(() => backend.leaveRoom(room.code));
    await tester.pump();

    expect(find.text('The match has ended'), findsOneWidget);
    expect(find.byType(DiceWidget), findsNothing);
  });

  test('an online result view offers no local rematch', () {
    const view = GameResultView(
      winnerName: 'Hana',
      accent: Colors.red,
      standings: [],
      onBackToMenu: _noop,
    );
    expect(view.onRematch, isNull);
  });
}

void _noop() {}
