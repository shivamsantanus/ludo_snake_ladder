import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    // Below the board-theme picker: scroll to it (the list builds lazily).
    await tester.scrollUntilVisible(find.text('Sound effects'), 200);
    expect(find.text('Sound effects'), findsOneWidget);

    // Back to the very top: stopping as soon as "Dark" is built can leave it
    // under the transparent app bar.
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pump();
    await tester.tap(find.text('Dark'));
    await tester.pump();

    expect(settings.themeMode, ThemeMode.dark);
  });

  group('persistence', () {
    test('load() returns defaults when nothing is saved', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await SettingsController.load();
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.soundEnabled, isTrue);
      expect(settings.hapticsEnabled, isTrue);
    });

    test('changes survive a reload (simulated relaunch)', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SettingsController.load();
      first.setThemeMode(ThemeMode.dark);
      first.setSoundEnabled(false);
      first.setHapticsEnabled(false);
      await first.pendingSave;

      final second = await SettingsController.load();
      expect(second.themeMode, ThemeMode.dark);
      expect(second.soundEnabled, isFalse);
      expect(second.hapticsEnabled, isFalse);
    });

    test('an unknown saved theme falls back to system', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.themeModeKey: 'neon',
        SettingsController.soundKey: false,
      });
      final settings = await SettingsController.load();
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.soundEnabled, isFalse);
      expect(settings.hapticsEnabled, isTrue);
    });

    test('the in-memory constructor never writes', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsController();
      settings.setThemeMode(ThemeMode.light);
      await settings.pendingSave;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SettingsController.themeModeKey), isNull);
    });
  });
}
