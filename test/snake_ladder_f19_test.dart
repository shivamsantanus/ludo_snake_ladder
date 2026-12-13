import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_session.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// F19: Snakes & Ladders level with Ludo. Corner player cards holding the die,
// the toss with its burst on a 1, the skip / zip / swallow token moves, and
// tokens fanned on a shared square.

const _players = [
  Player(id: 'a', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'b', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'c', name: 'Chitra', color: AppColors.playerAmber),
  Player(id: 'd', name: 'Dev', color: AppColors.playerBlue),
];

/// Ladder 5 → 26 and snake 43 → 17.
const _layout = BoardLayout(snakes: {43: 17}, ladders: {5: 26});

int _seedForFirstRoll(int target) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == target) return s;
  }
  throw StateError('no seed produced a first roll of $target');
}

class _FixedSession extends GameSession {
  @override
  final String? localPlayerId;
  const _FixedSession(this.localPlayerId);
}

const double _side = 400;
const double _cell = _side / 10;

/// Centre of square [n] on the test board, in pixels from its top-left.
Offset _square(int n) {
  final row = (n - 1) ~/ 10, i = (n - 1) % 10;
  return Offset(((row.isEven ? i : 9 - i) + 0.5) * _cell,
      ((9 - row) + 0.5) * _cell);
}

Future<void> _board(WidgetTester tester, Map<String, int> positions,
        {String? movingId, int players = 4}) =>
    tester.pumpWidget(MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.square(
          dimension: _side,
          child: SnakeLadderBoardView(
            positions: positions,
            players: _players.sublist(0, players),
            snakes: _layout.snakes,
            ladders: _layout.ladders,
            movingId: movingId,
          ),
        ),
      ),
    ));

/// The disc of player [id] (its transformed box).
Finder _disc(String id) => find
    .descendant(of: find.byKey(ValueKey(id)), matching: find.byType(Transform))
    .first;

Offset _at(WidgetTester tester, String id) => tester.getCenter(_disc(id));

void main() {
  group('engine', () {
    SnakeLadderGame game(int firstRoll) => SnakeLadderGame(
          _players.sublist(0, 2),
          layout: _layout,
          dice: Dice(seed: _seedForFirstRoll(firstRoll)),
        )
          ..diceSettle = Duration.zero
          ..stepDelay = const Duration(milliseconds: 5)
          ..ladderClimb = const Duration(milliseconds: 5)
          ..snakeSlide = const Duration(milliseconds: 5)
          ..noMoveLinger = Duration.zero;

    test('the mover is named while it walks and climbs, then cleared',
        () async {
      final g = game(3)..positions['a'] = 2; // 2 + 3 = 5, the ladder's foot
      final seen = <String?>{};
      final squares = <int>[];
      g.addListener(() {
        seen.add(g.movingId);
        if (squares.isEmpty || squares.last != g.positions['a']) {
          squares.add(g.positions['a']!);
        }
      });
      await g.rollAndMove();
      expect(squares, [2, 3, 4, 5, 26], reason: 'one square at a time');
      expect(seen, contains('a'));
      expect(g.movingId, isNull);
      g.dispose();
    });

    test('the die goes blank for the next player, but not after a 1',
        () async {
      final passed = game(3)..positions['a'] = 10;
      await passed.rollAndMove();
      expect(passed.turnManager.currentPlayer.id, 'b');
      expect(passed.lastRoll, 0);
      passed.dispose();

      final again = game(1);
      await again.rollAndMove();
      expect(again.turnManager.currentPlayer.id, 'a', reason: 'a 1 rolls again');
      expect(again.lastRoll, 1);
      expect(again.positions['a'], 1);
      again.dispose();
    });

    test('the real pacing: 130 ms skips, a 710 ms zip, a 1150 ms swallow', () {
      final g = SnakeLadderGame(_players.sublist(0, 2));
      expect(g.stepDelay, const Duration(milliseconds: 130));
      expect(g.ladderClimb, const Duration(milliseconds: 710));
      expect(g.snakeSlide, const Duration(milliseconds: 1150));
      g.dispose();
    });
  });

  group('fan', () {
    testWidgets('a lone token is full size on its square', (tester) async {
      await _board(tester, const {'a': 12, 'b': 30}, players: 2);
      expect(tester.getSize(_disc('a')).width, closeTo(0.6 * _cell, 0.01));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(12)));
    });

    testWidgets('two share side by side, three a triangle, four a square',
        (tester) async {
      await _board(tester, const {'a': 12, 'b': 12, 'c': 30, 'd': 30});
      for (final id in ['a', 'b']) {
        expect(tester.getSize(_disc(id)).width, closeTo(0.46 * _cell, 0.01));
      }
      expect(_at(tester, 'a'),
          within(distance: 0.01, from: _square(12) + const Offset(-9.2, 0)));
      expect(_at(tester, 'b'),
          within(distance: 0.01, from: _square(12) + const Offset(9.2, 0)));

      // Everyone at the start: four in a square, none on top of another.
      await _board(tester, const {'a': 0, 'b': 0, 'c': 0, 'd': 0});
      await tester.pump(const Duration(milliseconds: 300));
      final spots = {for (final p in _players) _at(tester, p.id)};
      expect(spots, hasLength(4));
      for (final spot in spots) {
        expect((spot - _square(1)).distance, closeTo(9.2 * 1.4142, 0.05));
      }

      expect(SnakeLadderBoardView.fanOffset(0, 3), const Offset(0, -0.2));
      expect(SnakeLadderBoardView.fanOffset(0, 1), Offset.zero);
    });

    testWidgets('a token joining a square shuffles the fan into place',
        (tester) async {
      await _board(tester, const {'a': 12, 'b': 30}, players: 2);
      await _board(tester, const {'a': 12, 'b': 12}, players: 2);
      // 'b' teleported (not a walk): it is simply there. 'a' shuffles left.
      await tester.pump(const Duration(milliseconds: 80));
      final mid = _at(tester, 'a').dx;
      expect(mid, lessThan(_square(12).dx));
      expect(mid, greaterThan(_square(12).dx - 9.2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_at(tester, 'a').dx, closeTo(_square(12).dx - 9.2, 0.01));
    });

    testWidgets('the token on the move stays out of the fan', (tester) async {
      await _board(tester, const {'a': 12, 'b': 12}, players: 2, movingId: 'b');
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(12)));
      expect(tester.getSize(_disc('a')).width, closeTo(0.6 * _cell, 0.01));
    });
  });

  group('motion', () {
    testWidgets('a step is a low skip to the next square', (tester) async {
      await _board(tester, const {'a': 3, 'b': 30}, players: 2);
      await _board(tester, const {'a': 4, 'b': 30}, players: 2, movingId: 'a');
      await tester.pump(const Duration(milliseconds: 65));
      final mid = _at(tester, 'a');
      expect(mid.dx, closeTo((_square(3).dx + _square(4).dx) / 2, 0.5));
      expect(mid.dy, lessThan(_square(3).dy - 0.1 * _cell),
          reason: 'lifted off the board mid-skip');
      await tester.pump(const Duration(milliseconds: 80));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(4)));
    });

    testWidgets('a ladder is a zip: crouch, shoot up, land', (tester) async {
      await _board(tester, const {'a': 5, 'b': 30}, players: 2, movingId: 'a');
      await _board(tester, const {'a': 26, 'b': 30}, players: 2, movingId: 'a');
      await tester.pump(const Duration(milliseconds: 60));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(5)),
          reason: 'still crouching at the foot');
      await tester.pump(const Duration(milliseconds: 220)); // mid-flight
      final mid = _at(tester, 'a');
      expect(mid.dy, lessThan(_square(5).dy - _cell * 0.4));
      expect(mid.dy, greaterThan(_square(26).dy + _cell * 0.2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(26)));
    });

    testWidgets('a snake swallows the token and it pops out of the tail',
        (tester) async {
      await _board(tester, const {'a': 43, 'b': 30}, players: 2, movingId: 'a');
      await _board(tester, const {'a': 17, 'b': 30}, players: 2, movingId: 'a');
      await tester.pump(const Duration(milliseconds: 500));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('a')),
              matching: find.byType(Transform)),
          findsNothing,
          reason: 'inside the snake: only the lump shows');
      await tester.pump(const Duration(milliseconds: 700));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(17)));
    });

    testWidgets('a jump with zero time (catching up) is instant',
        (tester) async {
      Widget board(int at) => MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.square(
                dimension: _side,
                child: SnakeLadderBoardView(
                  positions: {'a': at, 'b': 30},
                  players: _players.sublist(0, 2),
                  snakes: _layout.snakes,
                  ladders: _layout.ladders,
                  stepDuration: Duration.zero,
                  ladderDuration: Duration.zero,
                  snakeDuration: Duration.zero,
                ),
              ),
            ),
          );
      await tester.pumpWidget(board(43));
      await tester.pumpWidget(board(17));
      expect(_at(tester, 'a'), within(distance: 0.01, from: _square(17)));
    });
  });

  group('screen', () {
    Future<void> open(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(393, 851);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }

    Finder card(String id) => find.byKey(ValueKey('snl-card-$id'));
    Offset boardCentre(WidgetTester tester) =>
        tester.getCenter(find.byType(SnakeLadderBoardView));

    testWidgets('corner cards hold the die; no dock, no hint', (tester) async {
      await open(tester, SnakeLadderScreen(players: _players.sublist(0, 2)));

      expect(find.text('Tap to roll'), findsNothing);
      expect(find.byKey(const ValueKey('dice-timer-ring')), findsNothing);
      // Two players sit on opposite corners: first bottom-left.
      final board = boardCentre(tester);
      expect(tester.getCenter(card('a')).dy, greaterThan(board.dy));
      expect(tester.getCenter(card('a')).dx, lessThan(board.dx));
      expect(tester.getCenter(card('b')).dy, lessThan(board.dy));
      expect(tester.getCenter(card('b')).dx, greaterThan(board.dx));

      // The one die is in the active player's card, in their colour.
      expect(find.byType(DiceWidget), findsOneWidget);
      expect(find.descendant(of: card('a'), matching: find.byType(DiceWidget)),
          findsOneWidget);
      final die = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(die.accent, AppColors.playerRed);
      expect(die.rollStyle, DiceRollStyle.toss);
      expect(die.celebrateFace, 1);

      expect(find.descendant(of: card('a'), matching: find.text('Roll a 1')),
          findsOneWidget);
      expect(find.descendant(of: card('b'), matching: find.text('At start')),
          findsOneWidget);
      // Tall phone: the cards are rich, with a progress bar each.
      expect(find.byKey(const ValueKey('snl-card-progress')), findsNWidgets(2));
      await close(tester);
    });

    testWidgets('four players: clockwise from bottom-left', (tester) async {
      final game = SnakeLadderGame(_players, layout: _layout)
        ..positions['b'] = 41;
      await open(
          tester, SnakeLadderScreen(players: _players, existingGame: game));
      final board = boardCentre(tester);
      Offset rel(String id) => tester.getCenter(card(id)) - board;
      expect(rel('a').dx < 0 && rel('a').dy > 0, isTrue); // bottom-left
      expect(rel('b').dx < 0 && rel('b').dy < 0, isTrue); // top-left
      expect(rel('c').dx > 0 && rel('c').dy < 0, isTrue); // top-right
      expect(rel('d').dx > 0 && rel('d').dy > 0, isTrue); // bottom-right
      expect(find.text('Square 41'), findsOneWidget);
      await close(tester);
    });

    testWidgets("this device's own player sits bottom-left", (tester) async {
      await open(
          tester,
          const SnakeLadderScreen(
              players: _players, session: _FixedSession('c')));
      final board = boardCentre(tester);
      Offset rel(String id) => tester.getCenter(card(id)) - board;
      expect(rel('c').dx < 0 && rel('c').dy > 0, isTrue);
      expect(rel('d').dx < 0 && rel('d').dy < 0, isTrue, reason: 'next: top-left');
      // Not this device's turn: no timer to run, and it says whose roll.
      expect(find.text('Their roll'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a 1 bursts gold and tags the card "Again!"', (tester) async {
      final game = SnakeLadderGame(_players.sublist(0, 2),
          layout: _layout, dice: Dice(seed: _seedForFirstRoll(1)));
      await open(
          tester,
          SnakeLadderScreen(
              players: _players.sublist(0, 2), existingGame: game));

      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('ludo-card-again')), findsNothing,
          reason: 'not before the die lands');
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('dice-six-burst')), findsOneWidget);
      expect(find.byKey(const ValueKey('ludo-card-again')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 400));
      expect(game.positions['a'], 1);
      expect(game.turnManager.currentPlayer.id, 'a');
      expect(find.descendant(of: card('a'), matching: find.text('Your roll')),
          findsOneWidget);
      await close(tester);
    });

    testWidgets('the die pops across to the next card on a turn change',
        (tester) async {
      final game = SnakeLadderGame(_players.sublist(0, 2),
          layout: _layout, dice: Dice(seed: _seedForFirstRoll(3)))
        ..positions['a'] = 50;
      await open(
          tester,
          SnakeLadderScreen(
              players: _players.sublist(0, 2), existingGame: game));

      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump();
      // Toss (800) + three skips (390), then the turn passes.
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pump(const Duration(milliseconds: 500));
      expect(game.positions['a'], 53);
      expect(game.turnManager.currentPlayer.id, 'b');
      expect(find.descendant(of: card('b'), matching: find.byType(DiceWidget)),
          findsOneWidget);
      final die = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(die.accent, AppColors.playerGreen);
      expect(die.value, 0, reason: 'blank for the new player');
      expect(find.text('Square 53'), findsOneWidget);
      await close(tester);
    });
  });
}
