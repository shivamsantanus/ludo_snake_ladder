import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/screens/how_to_play_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

// F20: the pause button and card on a local match.

const _human = Player(id: 'a', name: 'Asha', color: Colors.red);
const _bot = Player(id: 'b', name: 'Bot 2', color: Colors.green, isBot: true);

final _button = find.byKey(const ValueKey('game-header-pause'));
final _card = find.byKey(const ValueKey('pause-card'));
final _resume = find.byKey(const ValueKey('pause-resume'));
final _help = find.byKey(const ValueKey('pause-help'));
final _quit = find.byKey(const ValueKey('pause-quit'));

int _seedFor(int face) {
  for (var s = 0;; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Time passing in small frames, so timers and controllers chain as they do
/// on a phone.
Future<void> _wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => screen)),
          child: const Text('Open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open'));
  await _settle(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

DiceWidget _die(WidgetTester tester) => tester
    .widget<DiceWidget>(find.byType(DiceWidget, skipOffstage: false));

/// Away to the home screen and back, as Android reports it.
Future<void> _background(WidgetTester tester, Duration away) async {
  final b = tester.binding;
  b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  b.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pump(away); // no frames are drawn, the clock moves on
  b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await _settle(tester);
}

/// Both games behind one face, so each rule is checked on each screen.
class _Match {
  final Widget screen;
  final int Function() lastRoll;

  /// Nothing under way, and a human to play.
  final bool Function() idle;

  /// The screen's auto-roll for a human, in seconds.
  final int autoRoll;
  _Match(this.screen, this.lastRoll, this.idle, this.autoRoll);

  /// Plays on until [idle], so closing doesn't cut a move short.
  Future<void> close(WidgetTester tester) async {
    for (var i = 0; i < 100 && !idle(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _close(tester);
  }
}

_Match _ludo(List<Player> players) {
  final game = LudoGame(players, dice: Dice(seed: _seedFor(3)));
  return _Match(LudoScreen(players: players, existingGame: game),
      () => game.lastRoll,
      () => game.canRoll && !game.currentPlayer.isBot,
      10);
}

_Match _snakes(List<Player> players) {
  final game = SnakeLadderGame(players,
      dice: Dice(seed: _seedFor(3)), layout: BoardLayout.classic());
  return _Match(SnakeLadderScreen(players: players, existingGame: game),
      () => game.lastRoll,
      () => game.canRoll && !game.turnManager.currentPlayer.isBot,
      5);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (name, make) in [('Ludo', _ludo), ('S&L', _snakes)]) {
    group(name, () {
      testWidgets("a human's die waits while paused, rolls after Resume",
          (tester) async {
        final m = make(const [_human, _bot]);
        await _open(tester, m.screen);
        await tester.tap(_button);
        await _settle(tester);
        expect(_card, findsOneWidget);
        expect(find.text("Asha's turn"), findsOneWidget);

        await _wait(tester, 15); // past the auto-roll
        expect(m.lastRoll(), 0);

        await tester.tap(_resume);
        await _settle(tester);
        expect(_card, findsNothing);
        await _wait(tester, m.autoRoll - 2); // from full: not yet
        expect(m.lastRoll(), 0);
        await _wait(tester, 3);
        expect(m.lastRoll(), isNot(0));
        await m.close(tester);
      });

      testWidgets("a bot doesn't play while paused", (tester) async {
        final m = make(const [_bot, _human]);
        await _open(tester, m.screen);
        await tester.tap(_button);
        await _settle(tester);
        expect(m.lastRoll(), 0, reason: 'paused before the bot rolled');
        await _wait(tester, 5);
        expect(m.lastRoll(), 0);

        await tester.tap(_resume);
        await _settle(tester);
        await _wait(tester, 1);
        expect(m.lastRoll(), isNot(0));
        await m.close(tester);
      });

      testWidgets('system back resumes; a tap outside does nothing',
          (tester) async {
        await _open(tester, make(const [_human, _bot]).screen);
        await tester.tap(_button);
        await _settle(tester);
        await tester.tapAt(const Offset(5, 5));
        await _settle(tester);
        expect(_card, findsOneWidget);

        await tester.binding.handlePopRoute();
        await _settle(tester);
        expect(_card, findsNothing);
        expect(find.text('Leave the game?'), findsNothing);
        expect(_die(tester).autoRollAfter, isNotNull);
        await _close(tester);
      });

      testWidgets('How to play from the card keeps the match on hold',
          (tester) async {
        await _open(tester, make(const [_human, _bot]).screen);
        await tester.tap(_button);
        await _settle(tester);
        await tester.tap(_help);
        await _settle(tester);
        expect(find.byType(HowToPlayScreen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await _settle(tester);
        expect(find.byType(HowToPlayScreen), findsNothing);
        expect(_card, findsOneWidget);
        expect(_die(tester).autoRollAfter, isNull);
        await _close(tester);
      });

      testWidgets('Quit goes home at once and leaves a save', (tester) async {
        await _open(tester, make(const [_human, _bot]).screen);
        await tester.tap(_button);
        await _settle(tester);
        await tester.tap(_quit);
        await _settle(tester);
        expect(find.text('Open'), findsOneWidget);
        expect(find.byType(DiceWidget), findsNothing);
        expect(find.text('Leave the game?'), findsNothing);
        expect(await tester.runAsync(GameStorage().load), isNotNull);
        await _close(tester);
      });

      testWidgets('the match pauses itself in the background', (tester) async {
        final m = make(const [_human, _bot]);
        await _open(tester, m.screen);
        // Longer than the auto-roll: the first frame back sees it run out.
        await _background(tester, const Duration(seconds: 30));
        expect(_card, findsOneWidget);
        await _wait(tester, 12);
        expect(m.lastRoll(), 0);
        // A roll that slipped through would have passed the turn to the bot.
        expect(find.text("Asha's turn"), findsOneWidget);

        // Again while paused: still one card.
        await _background(tester, const Duration(seconds: 30));
        expect(_card, findsOneWidget);
        await tester.tap(_resume);
        await _settle(tester);
        expect(_card, findsNothing);
        await _close(tester);
      });
    });
  }

  testWidgets('Ludo: a token choice waits while paused', (tester) async {
    final game = LudoGame(const [_human, _bot], dice: Dice(seed: _seedFor(3)));
    game.tokens['a']![0].steps = 5;
    game.tokens['a']![1].steps = 20;
    await _open(tester,
        LudoScreen(players: const [_human, _bot], existingGame: game));
    await tester.tap(find.byKey(const ValueKey('dice-tap')));
    await _wait(tester, 2);
    expect(game.movableTokens.length, 2);

    await tester.tap(_button);
    await _settle(tester);
    await _wait(tester, 15);
    expect(game.movableTokens.length, 2, reason: 'no auto-pick');

    await tester.tap(_resume);
    await _settle(tester);
    await _wait(tester, 11);
    expect(game.movableTokens, isEmpty);
    await _wait(tester, 4); // the bot's turn plays out
    await _close(tester);
  });

  testWidgets('a move under way finishes, then the next turn waits',
      (tester) async {
    final game = SnakeLadderGame(const [_human, _bot],
        dice: Dice(seed: _seedFor(3)), layout: BoardLayout.classic());
    game.positions['a'] = 10;
    await _open(tester,
        SnakeLadderScreen(players: const [_human, _bot], existingGame: game));
    await tester.tap(find.byKey(const ValueKey('dice-tap')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(_button);
    await _settle(tester);
    await _wait(tester, 10);
    expect(game.positions['a'], isNot(10));
    expect(game.positions['b'], 0);
    expect(game.canRoll, isTrue);
    expect(find.text("Bot 2's turn"), findsOneWidget);
    await _close(tester);
  });

  testWidgets('pausing during the winning move shows the results',
      (tester) async {
    final game = SnakeLadderGame(const [_human, _bot],
        dice: Dice(seed: _seedFor(3)), layout: BoardLayout.classic());
    game.positions['a'] = 97;
    await _open(tester,
        SnakeLadderScreen(players: const [_human, _bot], existingGame: game));
    await tester.tap(find.byKey(const ValueKey('dice-tap')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(_button);
    await _settle(tester);
    expect(_card, findsOneWidget);
    await _wait(tester, 4);
    expect(game.winnerId, 'a');
    expect(_card, findsNothing);
    expect(find.byType(GameResultView), findsOneWidget);
    expect(_button, findsNothing, reason: 'nothing left to pause');
    await _close(tester);
  });

  testWidgets('online: no pause button, and the background never pauses',
      (tester) async {
    for (final type in [GameStorage.ludo, GameStorage.snakeLadder]) {
      late MemoryOnlineBackend backend;
      late Room room;
      await tester.runAsync(() async {
        backend = MemoryOnlineBackend(random: Random(5));
        backend.debugSignInAs('host');
        room = await backend.createRoom(gameType: type, hostName: 'Hana');
        backend.debugSignInAs('guest');
        await backend.joinRoom(code: room.code, name: 'Gus');
        backend.debugSignInAs('host');
        room = await backend.startMatch(room.code);
      });
      final online = OnlineMatch(
          backend: backend, room: room, uid: 'host', dice: Dice(seed: 2));
      await _open(
          tester,
          type == GameStorage.ludo
              ? LudoScreen(players: room.players, online: online)
              : SnakeLadderScreen(players: room.players, online: online));
      expect(find.byType(DiceWidget), findsOneWidget);
      expect(_button, findsNothing);
      await _background(tester, const Duration(seconds: 1));
      expect(_card, findsNothing);
      await _close(tester);
      await tester.runAsync(backend.dispose);
    }
  });
}
