import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/widgets/turn_banner.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('shows the text with a color swatch during play', (tester) async {
    await tester.pumpWidget(_wrap(
      const TurnBanner(text: "Alice's turn", accent: Colors.red),
    ));

    expect(find.text("Alice's turn"), findsOneWidget);
    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events), findsNothing);
  });

  testWidgets('shows a trophy and no swatch when a winner is set', (tester) async {
    await tester.pumpWidget(_wrap(
      const TurnBanner(text: 'Bob wins!', accent: Colors.blue, isWinner: true),
    ));

    expect(find.text('Bob wins!'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNothing);
  });
}
