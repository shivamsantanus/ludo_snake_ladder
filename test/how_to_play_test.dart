import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/how_to_play_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

void main() {
  testWidgets('Ludo rules screen shows Ludo-specific rules', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const HowToPlayScreen(gameType: GameType.ludo),
    ));

    expect(find.text('How to play'), findsOneWidget);
    expect(find.text('Ludo'), findsOneWidget);
    expect(find.text('Leave the yard with a 6'), findsOneWidget);

    // A rule further down the lazy ListView is reachable by scrolling.
    await tester.scrollUntilVisible(
      find.text('Capture to send home'),
      120,
    );
    expect(find.text('Capture to send home'), findsOneWidget);

    // A Snakes & Ladders-only rule must not appear here.
    expect(find.text('Beware the snakes'), findsNothing);
  });

  testWidgets('Snakes & Ladders rules screen shows S&L-specific rules',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const HowToPlayScreen(gameType: GameType.snakeAndLadder),
    ));

    expect(find.text('Snakes & Ladders'), findsOneWidget);
    expect(find.text('Climb the ladders'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Land exactly on 100'),
      120,
    );
    expect(find.text('Land exactly on 100'), findsOneWidget);

    // A Ludo-only rule must not appear here.
    expect(find.text('Leave the yard with a 6'), findsNothing);
  });
}
