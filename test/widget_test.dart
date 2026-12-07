// Smoke test: the app shows the branded splash, then lands on the home screen
// with both game options.

import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/main.dart';

void main() {
  testWidgets('app boots through the splash to the home screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(LudoSnakeLadderApp(settings: SettingsController()));

    // Splash shows the brand wordmark first.
    expect(find.text('Board Games'), findsOneWidget);

    // Let the entrance animation finish (900ms) and fire the delayed hand-off
    // timer (450ms), then run the fade into home and its opening animation.
    // (No pumpAndSettle: home's floating background never settles.)
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));

    expect(find.text('Ludo'), findsOneWidget);
    expect(find.text('Snakes & Ladders'), findsOneWidget);
  });
}
