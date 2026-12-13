import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_match_engine.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

// F14 — Ludo motion polish (user's picks from the motion demo): moves skip a
// low hop per cell with no rests (130 ms), a token LEAPS out of the yard, the
// last hop home is a leap with a gold burst, a captured token is KNOCKED OUT
// in one spinning arc back to its yard, and the die POPS between cards. The
// engine waits exactly as long as each animation, so online devices (which
// replay the same delays) stay in step.

int _seedForFirstRoll(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

const _ms = Duration(milliseconds: 1);

LudoGame _game(int firstRoll) =>
    LudoGame(_players, dice: Dice(seed: _seedForFirstRoll(firstRoll)))
      ..rollRevealDelay = Duration.zero;

void main() {
  group('engine timing', () {
    test('defaults: 130 ms a cell, 450 ms leap, 360 ms home, 720 ms knock', () {
      final g = LudoGame(_players);
      expect(g.stepDelay, const Duration(milliseconds: 130));
      expect(g.enterDelay, const Duration(milliseconds: 450));
      expect(g.homeLeapDelay, const Duration(milliseconds: 360));
      expect(g.captureDelay, const Duration(milliseconds: 720));
    });

    testWidgets('leaving the yard waits for the leap', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final game = _game(6);
      game.rollDice();
      await tester.pump(_ms);
      game.selectToken(game.movableTokens.first);
      expect(game.tokens['a']![0].steps, 1, reason: 'lands on the start cell');
      expect(game.isAnimating, isTrue);

      await tester.pump(game.enterDelay - _ms * 20);
      expect(game.isAnimating, isTrue, reason: 'still mid-leap');
      await tester.pump(_ms * 40);
      expect(game.isAnimating, isFalse);
      expect(game.canRoll, isTrue, reason: 'a 6 rolls again');
      game.dispose();
    });

    testWidgets('the last cell into the centre waits for the home leap',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      final game = _game(3);
      final token = game.tokens['a']![0]..steps = 54;
      game.rollDice();
      await tester.pump(_ms);
      expect(token.steps, 55);
      await tester.pump(game.stepDelay);
      expect(token.steps, 56);
      await tester.pump(game.stepDelay);
      expect(token.isHome, isTrue);
      // The home leap is longer than a normal cell.
      await tester.pump(game.stepDelay + _ms * 20);
      expect(game.isAnimating, isTrue);
      await tester.pump(game.homeLeapDelay - game.stepDelay);
      expect(game.isAnimating, isFalse);
      expect(game.canRoll, isTrue, reason: 'a token home rolls again');
      game.dispose();
    });

    testWidgets('a capture knocks the token home at once, then waits',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      final game = _game(3);
      game.tokens['a']![0].steps = 25; // red, lands on shared cell 27
      final victim = game.tokens['b']![0]..steps = 2; // yellow on cell 27
      game.rollDice();
      await tester.pump(_ms);
      await tester.pump(game.stepDelay * 2); // hops 2 and 3
      expect(game.tokens['a']![0].steps, 28);
      expect(victim.steps, 2, reason: 'hit only once the capturer lands');

      await tester.pump(game.stepDelay);
      expect(victim.steps, 0, reason: 'knocked straight to the yard');
      expect(game.isAnimating, isTrue);
      await tester.pump(game.captureDelay - _ms * 20);
      expect(game.isAnimating, isTrue, reason: 'the knock-out still flying');
      await tester.pump(_ms * 40);
      expect(game.isAnimating, isFalse);
      expect(game.canRoll, isTrue, reason: 'a capture rolls again');
      game.dispose();
    });

    test('online fast-forward zeroes every motion delay, then restores', () {
      final game = LudoGame(_players);
      final engine = LudoMatchEngine(game)..fastForward = true;
      expect(game.stepDelay, Duration.zero);
      expect(game.enterDelay, Duration.zero);
      expect(game.homeLeapDelay, Duration.zero);
      expect(game.captureDelay, Duration.zero);
      engine.fastForward = false;
      expect(game.enterDelay, const Duration(milliseconds: 450));
      expect(game.homeLeapDelay, const Duration(milliseconds: 360));
      expect(game.captureDelay, const Duration(milliseconds: 720));
      game.dispose();
    });
  });

  group('board motion', () {
    Future<LudoGame> board(WidgetTester tester, {bool still = false}) async {
      final game = LudoGame(_players);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Center(
            child: SizedBox.square(
              dimension: 300,
              child: ListenableBuilder(
                listenable: game,
                builder: (context, _) =>
                    LudoBoard(game: game, onTokenTap: (_) {}),
              ),
            ),
          ),
        ),
      ));
      return game;
    }

    Finder piece(String key) => find.descendant(
        of: find.byKey(ValueKey(key)), matching: find.byType(TokenPiece));
    TokenPose pose(WidgetTester tester, String key) =>
        tester.widget<TokenPiece>(piece(key)).pose;

    // Set a token's steps the way the engine does mid-move.
    void move(LudoGame game, String pid, int steps, {bool moving = true}) {
      game.isAnimating = moving;
      game.tokens[pid]![0].steps = steps;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      game.notifyListeners();
    }

    testWidgets('a token leaps out of the yard in a high arc', (tester) async {
      final game = await board(tester);
      final slot = tester.getCenter(piece('red-0'));
      move(game, 'a', 1);
      await tester.pump();
      await tester.pump(game.enterDelay ~/ 2);
      final mid = tester.getCenter(piece('red-0'));
      expect(mid, isNot(slot), reason: 'on its way');
      expect(pose(tester, 'red-0').lift, greaterThan(1),
          reason: 'well above the board mid-leap');

      await tester.pump(game.enterDelay);
      expect(pose(tester, 'red-0').lift, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(pose(tester, 'red-0'), TokenPose.rest);
    });

    testWidgets('a captured token jolts on its cell, then flies home spinning',
        (tester) async {
      final game = await board(tester);
      move(game, 'b', 2, moving: false); // already out there
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final hit = tester.getCenter(piece('yellow-0'));

      move(game, 'b', 0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getCenter(piece('yellow-0')), hit,
          reason: 'still on the cell it was hit on');
      expect(pose(tester, 'yellow-0').shake, isNot(0));

      await tester.pump(const Duration(milliseconds: 350));
      final flying = pose(tester, 'yellow-0');
      expect(flying.lift, greaterThan(1));
      expect(flying.turn, greaterThan(0));

      await tester.pump(game.captureDelay);
      await tester.pump(const Duration(seconds: 1));
      expect(pose(tester, 'yellow-0'), TokenPose.rest);
      expect(tester.getCenter(piece('yellow-0')), isNot(hit));
    });

    testWidgets('zero delays (online catch-up) snap with no motion',
        (tester) async {
      final game = await board(tester);
      game.enterDelay = Duration.zero;
      move(game, 'a', 1);
      await tester.pump();
      final at = tester.getCenter(piece('red-0'));
      expect(pose(tester, 'red-0'), TokenPose.rest);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(piece('red-0')), at, reason: 'already there');
    });

    testWidgets('"reduce motion" snaps too', (tester) async {
      final game = await board(tester, still: true);
      move(game, 'a', 1);
      await tester.pump();
      final at = tester.getCenter(piece('red-0'));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(piece('red-0')), at);
    });
  });

  testWidgets('the die pops out of the old card and into the new one',
      (tester) async {
    final game = LudoGame(_players, dice: Dice(seed: _seedForFirstRoll(2)))
      ..noMoveLinger = Duration.zero;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: LudoScreen(players: _players, existingGame: game),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final dice = find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter is DicePainter);
    Finder inCard(String color) => find.descendant(
        of: find.byKey(ValueKey('ludo-card-$color')), matching: dice);

    // A 2 with every token in the yard: no move, the turn passes to yellow.
    await tester.tap(find.byKey(const ValueKey('dice-tap')));
    for (var i = 0; i < 60 && game.currentPlayerIndex == 0; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game.currentPlayerIndex, 1);
    await tester.pump(const Duration(milliseconds: 40));
    expect(inCard('red'), findsOneWidget,
        reason: 'a copy shrinks out of the card it left');
    expect(inCard('yellow'), findsOneWidget);
    // The scale the real die pops in with.
    double popScale() => tester
        .widget<Transform>(find.byKey(const ValueKey('ludo-die-pop')))
        .transform
        .entry(0, 0); // x scale (z stays 1)
    expect(popScale(), lessThan(0.01), reason: 'the real die waits to pop in');

    await tester.pump(const Duration(milliseconds: 450));
    expect(inCard('red'), findsNothing);
    expect(inCard('yellow'), findsOneWidget);
    expect(popScale(), closeTo(1, 0.001));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
