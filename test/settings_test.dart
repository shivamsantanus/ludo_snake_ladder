import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

void main() {
  test('SettingsController updates and notifies', () {
    final settings = SettingsController();
    var notified = 0;
    settings.addListener(() => notified++);

    expect(settings.themeMode, ThemeMode.system);
    expect(settings.soundEnabled, isTrue);

    settings.setThemeMode(ThemeMode.dark);
    settings.setSoundEnabled(false);
    settings.setHapticsEnabled(false);

    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.soundEnabled, isFalse);
    expect(settings.hapticsEnabled, isFalse);
    expect(notified, 3);

    // Setting the same value again does not notify.
    settings.setThemeMode(ThemeMode.dark);
    expect(notified, 3);
  });

  testWidgets('Settings screen toggles dark mode via the controller',
      (tester) async {
    final settings = SettingsController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SettingsScreen(settings: settings),
    ));

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Sound effects'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pump();

    expect(settings.themeMode, ThemeMode.dark);
  });
}
