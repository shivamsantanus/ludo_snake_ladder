import 'package:flutter/material.dart';

import 'core/ads_service.dart';
import 'core/audio_service.dart';
import 'core/haptics_service.dart';
import 'core/settings_controller.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  // Must run before constructing AudioPlayers / touching any plugin channel.
  WidgetsFlutterBinding.ensureInitialized();
  // Saved theme + sound/haptics toggles. A quick local read, done before the
  // first frame so the app never flashes the wrong theme (the native splash
  // covers the wait). Falls back to defaults on any error.
  final settings = await SettingsController.load();
  AudioService.instance.configure(settings);
  HapticsService.instance.configure(settings);
  // Fire-and-forget: gathers ad consent (Google's form for EEA/UK users), then
  // starts the Mobile Ads SDK on Android/iOS (no-op elsewhere). Not awaited:
  // the UI shouldn't wait on it, and banners load once ads are allowed.
  AdsService.instance.initialize();
  runApp(LudoSnakeLadderApp(settings: settings));
}

class LudoSnakeLadderApp extends StatelessWidget {
  final SettingsController settings;

  const LudoSnakeLadderApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final board = settings.boardTheme;
        final tokens = settings.tokenSkin;
        final dice = settings.diceSkin;
        return MaterialApp(
          title: 'Ludo & Snakes and Ladders',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light,
              skin: board.skinFor(Brightness.light),
              tokens: tokens,
              dice: dice),
          darkTheme: AppTheme.build(Brightness.dark,
              skin: board.skinFor(Brightness.dark),
              tokens: tokens,
              dice: dice),
          themeMode: settings.themeMode,
          home: SplashScreen(settings: settings),
        );
      },
    );
  }
}
