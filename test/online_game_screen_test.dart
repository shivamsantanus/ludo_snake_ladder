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
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';
import 'package:ludo_snake_ladder/widgets/online_status_bar.dart';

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

  // F15: a player away too long is out; reopening the board says so.
  testWidgets('a removed player sees they left the match', (tester) async {
    await tester.runAsync(() async {
      await _startRoom(GameStorage.ludo);
      await backend.publishAction(
        room.code,
        const MatchAction(
            seq: 0, playerId: 'p1', type: MatchActionType.forfeit, value: 0),
      );
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('guest')),
    ));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();

    expect(find.text('You left the match'), findsOneWidget);
    expect(find.text('You were away too long and left the match.'),
        findsOneWidget);
    // Not the result screen, even though Hana won by it.
    expect(find.byType(GameResultView), findsNothing);
  });

  testWidgets("the others see a seat that left: faded card, 'Left'",
      (tester) async {
    await tester.runAsync(() async {
      backend = MemoryOnlineBackend(random: Random(5));
      backend.debugSignInAs('host');
      room = await backend.createRoom(
          gameType: GameStorage.ludo, hostName: 'Hana');
      for (final (uid, name) in [('guest', 'Gus'), ('guest2', 'Ivy')]) {
        backend.debugSignInAs(uid);
        await backend.joinRoom(code: room.code, name: name);
      }
      backend.debugSignInAs('host');
      room = await backend.startMatch(room.code);
      await backend.publishAction(
        room.code,
        const MatchAction(
            seq: 0, playerId: 'p2', type: MatchActionType.forfeit, value: 0),
      );
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: room.players, online: _as('guest')),
    ));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();

    expect(find.byKey(const ValueKey('ludo-card-left')), findsOneWidget);
    expect(find.text('You left the match'), findsNothing);
    expect(find.byType(GameResultView), findsNothing, reason: 'play goes on');
  });

  testWidgets('a card shows the away countdown', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SizedBox(
          width: 220,
          child: LudoPlayerCard(
            name: 'Gus',
            isBot: false,
            color: Colors.green,
            active: false,
            dieOnRight: true,
            tokensHome: 1,
            away: awayLabel(const Duration(seconds: 105)),
          ),
        ),
      ),
    ));
    expect(find.text('Away · 1:45'), findsOneWidget);
  });

  // F5: rematch keeps the room. A forfeit decides a 2-player match at once.
  Future<void> hanaWins() async {
    await _startRoom(GameStorage.ludo);
    await backend.publishAction(
      room.code,
      const MatchAction(
          seq: 0, playerId: 'p1', type: MatchActionType.forfeit, value: 0),
    );
  }

  testWidgets("the host's result view offers a rematch in the room",
      (tester) async {
    await tester.runAsync(hanaWins);
    Object? popped = 'still open';
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            popped = await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  LudoScreen(players: room.players, online: _as('host')),
            ));
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(GameResultView), findsOneWidget);
    expect(find.byKey(const ValueKey('result-rematch')), findsOneWidget);
    expect(find.text('Everyone goes back to room ${room.code}'), findsOneWidget);
    expect(find.text('Close room'), findsOneWidget);
    // The host saw the result, so the room is marked finished.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect((await tester.runAsync(() => backend.watchRoom(room.code).first))!
        .status, RoomStatus.finished);

    await tester.tap(find.byKey(const ValueKey('result-rematch')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(popped, OnlineMatch.rematchResult,
        reason: 'the board goes back to the room for round 2');
    final next = await tester.runAsync(() => backend.watchRoom(room.code).first);
    expect(next!.round, 2);
    expect(next.lastWinner, 'Hana');
    expect(next.status, RoomStatus.waiting);
  });

  testWidgets("a guest's result view waits for the host's call",
      (tester) async {
    await tester.runAsync(() async {
      backend = MemoryOnlineBackend(random: Random(5));
      backend.debugSignInAs('host');
      room = await backend.createRoom(
          gameType: GameStorage.snakeLadder, hostName: 'Hana');
      for (final (uid, name) in [('guest', 'Gus'), ('guest2', 'Ivy')]) {
        backend.debugSignInAs(uid);
        await backend.joinRoom(code: room.code, name: name);
      }
      backend.debugSignInAs('host');
      room = await backend.startMatch(room.code);
      // Ivy and then Hana drop out: Gus is the last one left.
      for (final (seq, id) in [(0, 'p2'), (1, 'p0')]) {
        await backend.publishAction(
            room.code,
            MatchAction(
                seq: seq,
                playerId: id,
                type: MatchActionType.forfeit,
                value: 0));
      }
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SnakeLadderScreen(players: room.players, online: _as('guest')),
    ));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(GameResultView), findsOneWidget);
    expect(find.byKey(const ValueKey('result-rematch')), findsNothing);
    expect(find.text('Waiting for Hana to call a rematch…'), findsOneWidget);
    expect(find.text('Leave room'), findsOneWidget);

    // The host closing the room instead: say so, no spinner.
    backend.debugSignInAs('host');
    await tester.runAsync(() => backend.leaveRoom(room.code));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Hana closed the room.'), findsOneWidget);
    expect(find.text('Back to menu'), findsOneWidget);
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
