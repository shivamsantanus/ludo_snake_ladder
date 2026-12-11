import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// Found on the Redmi in the R2 release pass: with "Leave the game?" open, a
// local match kept playing behind the dialog (the human's die auto-rolled, the
// token auto-picked, the bot took its turns). The dialog now holds the match.

int _seedForFirstRoll(int target) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == target) return s;
  }
  throw StateError('no seed produced a first roll of $target');
}

const _players = [
  Player(id: 'a', name: 'Alice', color: Colors.red),
  Player(id: 'b', name: 'Bob', color: Colors.green),
];

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => screen)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open'));
  await _settle(tester);
}

DiceWidget _die(WidgetTester tester) =>
    tester.widget<DiceWidget>(find.byType(DiceWidget));

void main() {
  test('autoMovePaused holds a pending token choice and re-arms on resume',
      () async {
    final game = LudoGame(_players, dice: Dice(seed: _seedForFirstRoll(6)))
      ..rollRevealDelay = Duration.zero
      ..stepDelay = Duration.zero
      ..enterDelay = Duration.zero
      ..autoMoveAfter = const Duration(milliseconds: 40);
    game.tokens['a']![0].steps = 5; // one token out → a 6 gives a real choice

    await game.rollDice();
    expect(game.movableTokens.length, greaterThan(1));

    game.autoMovePaused = true;
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(game.movableTokens.length, greaterThan(1),
        reason: 'no auto-pick while paused');

    game.autoMovePaused = false;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(game.movableTokens, isEmpty,
        reason: 'un-pausing re-arms the auto-pick');
    game.dispose();
  });

  testWidgets('S&L: the leave dialog disarms auto-roll until Keep playing',
      (tester) async {
    await _open(tester, const SnakeLadderScreen(players: _players));
    expect(_die(tester).autoRollAfter, isNotNull);

    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.text('Leave the game?'), findsOneWidget);
    // A local match stays resumable, so the copy no longer says it's lost.
    expect(find.textContaining('"Resume game"'), findsOneWidget);
    expect(find.textContaining('will be lost'), findsNothing);
    expect(_die(tester).autoRollAfter, isNull);

    // Well past the 5s anti-stall: still nobody has rolled.
    await tester.pump(const Duration(seconds: 7));
    expect(_die(tester).value, 0);

    await tester.tap(find.text('Keep playing'));
    await _settle(tester);
    expect(_die(tester).autoRollAfter, isNotNull);

    // Leave cleanly (no timers left pending).
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    await tester.tap(find.text('Quit'));
    await _settle(tester);
  });

  testWidgets('Ludo: the leave dialog disarms auto-roll until Keep playing',
      (tester) async {
    await _open(tester, const LudoScreen(players: _players));
    expect(_die(tester).autoRollAfter, isNotNull);

    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(_die(tester).autoRollAfter, isNull);

    await tester.pump(const Duration(seconds: 7));
    expect(_die(tester).value, 0);

    await tester.tap(find.text('Keep playing'));
    await _settle(tester);
    expect(_die(tester).autoRollAfter, isNotNull);

    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    await tester.tap(find.text('Quit'));
    await _settle(tester);
  });
}
