// F19 part 3: in Snakes & Ladders the first to 100 takes 1st place and the
// rest play on for 2nd, 3rd… (as Ludo's F16). The online lock-step test is
// in match_sync_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_event.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

const _a = Player(id: 'a', name: 'Asha', color: AppColors.playerRed);
const _b = Player(id: 'b', name: 'Ben', color: AppColors.playerGreen);
const _c = Player(id: 'c', name: 'Chitra', color: AppColors.playerAmber);

/// No snakes or ladders, so a roll lands where it says.
const _plain = BoardLayout(snakes: {}, ladders: {});

SnakeLadderGame _game(List<Player> players) =>
    SnakeLadderGame(players, layout: _plain)
      ..diceSettle = Duration.zero
      ..stepDelay = Duration.zero
      ..ladderClimb = Duration.zero
      ..snakeSlide = Duration.zero
      ..noMoveLinger = Duration.zero;

void main() {
  group('engine', () {
    test('first to 100 takes 1st place and the rest play on', () async {
      final g = _game([_a, _b, _c])
        ..positions['a'] = 97
        ..positions['b'] = 50
        ..positions['c'] = 20;
      final events = <GameEvent>[];
      g.events.listen(events.add);

      await g.rollAndMove(forceRoll: 3);
      await Future<void>.delayed(Duration.zero);
      expect(g.finishOrder, ['a']);
      expect(g.placeOf('a'), 1);
      expect(g.winnerId, isNull, reason: 'two are still playing');
      expect(g.positions['a'], 100, reason: 'the token stays on 100');
      expect(events.where((e) => e.turningPoint), [GameEvent.placed]);
      expect(g.turnManager.currentPlayer.id, 'b');

      // The finisher is skipped from now on.
      await g.rollAndMove(forceRoll: 2); // b → 52
      expect(g.turnManager.currentPlayer.id, 'c');
      await g.rollAndMove(forceRoll: 2); // c → 22
      expect(g.turnManager.currentPlayer.id, 'b');
      g.dispose();
    });

    test('the second finisher of three ends the match', () async {
      final g = _game([_a, _b, _c])
        ..positions['a'] = 100
        ..positions['b'] = 98
        ..positions['c'] = 40;
      g.finishOrder.add('a');
      g.turnManager.nextTurn(); // b's turn
      final events = <GameEvent>[];
      g.events.listen(events.add);

      await g.rollAndMove(forceRoll: 2);
      await Future<void>.delayed(Duration.zero);
      expect(g.finishOrder, ['a', 'b']);
      expect(g.winnerId, 'a', reason: '1st place wins');
      expect(events.where((e) => e.turningPoint), [GameEvent.win]);
      expect(g.canRoll, isFalse);
      expect(g.ranking.map((p) => p.id), ['a', 'b', 'c']);
      g.dispose();
    });

    test('two players: the first to 100 ends it at once', () async {
      final g = _game([_a, _b])..positions['a'] = 99;
      await g.rollAndMove(forceRoll: 1);
      expect(g.winnerId, 'a');
      expect(g.finishOrder, ['a']);
      g.dispose();
    });

    test('a finishing 1 does not roll again', () async {
      final g = _game([_a, _b, _c])..positions['a'] = 99;
      await g.rollAndMove(forceRoll: 1);
      expect(g.placeOf('a'), 1);
      expect(g.turnManager.currentPlayer.id, 'b');
      expect(g.lastRoll, 0, reason: 'a blank die for the next player');
      g.dispose();
    });

    test('ranking: places, then furthest up, then those who left', () {
      const d = Player(id: 'd', name: 'Dev', color: AppColors.playerBlue);
      final g = _game([_a, _b, _c, d])
        ..positions['a'] = 30
        ..positions['b'] = 100
        ..positions['c'] = 30
        ..positions['d'] = 80;
      g.finishOrder.add('b');
      g.forfeit('d');
      // a and c tie on 30: seat order.
      expect(g.ranking.map((p) => p.id), ['b', 'a', 'c', 'd']);
      g.dispose();
    });

    test('a finished player cannot forfeit; the last one left ends it', () {
      final g = _game([_a, _b, _c])..positions['a'] = 100;
      g.finishOrder.add('a');
      g.forfeit('a');
      expect(g.hasLeft('a'), isFalse);
      g.forfeit('b');
      expect(g.winnerId, 'a', reason: 'only c is still playing');
      expect(g.ranking.map((p) => p.id), ['a', 'c', 'b']);
      g.dispose();
    });

    test('places are saved, restored and cleared by a rematch', () {
      final g = _game([_a, _b, _c])..positions['b'] = 100;
      g.finishOrder.add('b');
      final back = SnakeLadderGame.fromJson([_a, _b, _c], g.toJson());
      expect(back.finishOrder, ['b']);
      expect(back.isOut('b'), isTrue);
      back.reset();
      expect(back.finishOrder, isEmpty);
      g.dispose();
      back.dispose();
    });

    test('an older save with a winner but no places still ranks them', () {
      final json = _game([_a, _b]).toJson()
        ..remove('finishOrder')
        ..['winnerId'] = 'b';
      final back = SnakeLadderGame.fromJson([_a, _b], json);
      expect(back.finishOrder, ['b']);
      expect(back.ranking.first.id, 'b');
      back.dispose();
    });
  });

  group('screen', () {
    Future<void> open(WidgetTester tester, SnakeLadderGame game) async {
      tester.view.physicalSize = const Size(393, 851);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: SnakeLadderScreen(players: game.players, existingGame: game),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }

    testWidgets('a finisher\'s card shows a medal and "1st place"',
        (tester) async {
      final game = SnakeLadderGame([_a, _b, _c], layout: _plain)
        ..positions['a'] = 100
        ..positions['b'] = 40;
      game.finishOrder.add('a');
      game.turnManager.nextTurn();
      await open(tester, game);

      final card = find.byKey(const ValueKey('snl-card-a'));
      expect(
          find.descendant(
              of: card, matching: find.byKey(const ValueKey('ludo-card-medal'))),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('1st place')),
          findsOneWidget);
      expect(find.byType(GameResultView), findsNothing,
          reason: 'the match plays on');
      await close(tester);
    });

    testWidgets('the results list everyone by place', (tester) async {
      final game = SnakeLadderGame([_a, _b, _c], layout: _plain)
        ..positions['a'] = 100
        ..positions['b'] = 100
        ..positions['c'] = 63
        ..winnerId = 'b';
      game.finishOrder.addAll(['b', 'a']);
      await open(tester, game);

      final view = tester.widget<GameResultView>(find.byType(GameResultView));
      expect(view.winnerName, 'Ben');
      expect(view.standings.map((s) => s.name), ['Ben', 'Asha', 'Chitra']);
      expect(view.standings.map((s) => s.detail),
          ['Finished', 'Finished', 'Square 63']);
      await close(tester);
    });
  });
}
