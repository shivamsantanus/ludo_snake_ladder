// F16: a finished player's card shows a place medal and "1st place".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/games/ludo/ludo_medal.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, {int? place}) =>
      tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 180,
            child: LudoPlayerCard(
              name: 'Asha',
              isBot: false,
              color: Colors.red,
              active: false,
              dieOnRight: true,
              tokensHome: 4,
              place: place,
            ),
          ),
        ),
      ));

  testWidgets('a playing card has its avatar, no medal', (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('ludo-card-medal')), findsNothing);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('a finished card swaps the avatar for its place medal',
      (tester) async {
    await pump(tester, place: 2);
    expect(find.byKey(const ValueKey('ludo-card-medal')), findsOneWidget);
    final medal = tester.widget<PlaceMedal>(
        find.byKey(const ValueKey('ludo-card-medal')));
    expect(medal.place, 2);
    expect(medal.ribbon, isNull, reason: 'the card shows the bare medal');
    expect(find.text('2nd place'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
