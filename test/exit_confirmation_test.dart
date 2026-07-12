import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _players = [
  Player(id: 'p0', name: 'Alice', color: Colors.red),
  Player(id: 'p1', name: 'Bob', color: Colors.green),
];

/// Settle transitions WITHOUT running long enough to trigger the dice's 5s
/// auto-roll countdown. `pumpAndSettle` would spin the full countdown (an
/// always-running animation on the game screen), fire an auto-roll, and leave
/// the game's move timer pending at dispose. A bounded pump covers the route /
/// dialog transitions (~300ms) while staying well under the auto-roll window.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Pumps a tiny app whose home pushes the game screen, so back navigation has
/// somewhere to return to (and we can assert whether we left the game).
Future<void> _openGame(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const SnakeLadderScreen(players: _players),
            )),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open'));
  await _settle(tester);
  expect(find.text('Snakes & Ladders'), findsOneWidget);
}

void main() {
  testWidgets('back mid-game asks for confirmation and can be cancelled',
      (tester) async {
    await _openGame(tester);

    // Tap the AppBar back button.
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);

    // Confirmation dialog appears — we have NOT left the game yet.
    expect(find.text('Leave the game?'), findsOneWidget);
    expect(find.text('Snakes & Ladders'), findsOneWidget);

    // "Keep playing" dismisses the dialog and stays in the game.
    await tester.tap(find.text('Keep playing'));
    await _settle(tester);
    expect(find.text('Leave the game?'), findsNothing);
    expect(find.text('Snakes & Ladders'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
  });

  testWidgets('confirming quit leaves the game', (tester) async {
    await _openGame(tester);

    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);
    expect(find.text('Leave the game?'), findsOneWidget);

    await tester.tap(find.text('Quit'));
    await _settle(tester);

    // Back on the launching screen.
    expect(find.text('Snakes & Ladders'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });
}
