import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/player_setup_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

/// Colour of the swatch dot that carries the "selected" check mark, for each
/// seat card in on-screen order.
List<Color> _selectedColors(WidgetTester tester) {
  final checks = find.byIcon(Icons.check_rounded);
  // Index the finder per seat — the check is a shared `const Icon`, so
  // matching by widget instance would hit every seat at once.
  return List.generate(checks.evaluate().length, (k) {
    // The check sits inside several AnimatedContainers; the swatch dot is
    // the one that is exactly 26 wide.
    final dot = tester
        .widgetList<AnimatedContainer>(find.ancestor(
          of: checks.at(k),
          matching: find.byType(AnimatedContainer),
        ))
        .firstWhere((c) => c.constraints?.maxWidth == 26);
    return (dot.decoration! as BoxDecoration).color!;
  });
}

/// The [seat]-th (0-based) swatch dot of [color] — one dot per colour per card.
Finder _dot(Color color, int seat) {
  final dots = find.byWidgetPredicate((w) =>
      w is AnimatedContainer &&
      w.decoration is BoxDecoration &&
      (w.decoration! as BoxDecoration).color == color &&
      (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
      w.constraints?.maxWidth == 26);
  return dots.at(seat);
}

void main() {
  Future<void> pumpSetup(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const PlayerSetupScreen(gameType: GameType.ludo),
    ));
  }

  testWidgets('seats start with the default colour order', (tester) async {
    await pumpSetup(tester);
    expect(_selectedColors(tester),
        [AppColors.players[0], AppColors.players[1]]);
  });

  testWidgets('tapping a colour held by another seat swaps the two',
      (tester) async {
    await pumpSetup(tester);
    final c0 = AppColors.players[0];
    final c1 = AppColors.players[1];

    // Seat 2 (index 1) taps seat 1's colour.
    await tester.tap(_dot(c0, 1));
    await tester.pump();

    expect(_selectedColors(tester), [c1, c0]);
  });

  testWidgets('tapping a colour no visible seat holds just assigns it',
      (tester) async {
    await pumpSetup(tester);
    final c2 = AppColors.players[2]; // held by hidden seat 3 at 2 players

    await tester.tap(_dot(c2, 0));
    await tester.pump();

    // Seat 1 takes c2; the hidden seat inherits seat 1's old colour, so
    // nothing is ever double-assigned.
    expect(_selectedColors(tester), [c2, AppColors.players[1]]);
  });

  testWidgets('tapping your own colour changes nothing', (tester) async {
    await pumpSetup(tester);
    await tester.tap(_dot(AppColors.players[0], 0));
    await tester.pump();
    expect(_selectedColors(tester),
        [AppColors.players[0], AppColors.players[1]]);
  });
}
