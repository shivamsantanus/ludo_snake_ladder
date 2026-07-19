import 'package:flutter/material.dart';

import 'core/ads_service.dart';
import 'core/audio_service.dart';
import 'core/haptics_service.dart';
import 'core/settings_controller.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
  // Must run before constructing AudioPlayers / touching any plugin channel.
  WidgetsFlutterBinding.ensureInitialized();
  final settings = SettingsController();
  AudioService.instance.configure(settings);
  HapticsService.instance.configure(settings);
  // Fire-and-forget: initializes the Mobile Ads SDK on Android/iOS (no-op
  // elsewhere) so banners can load. Not awaited — the UI shouldn't wait on it.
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
        return MaterialApp(
          title: 'Ludo & Snakes and Ladders',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: settings.themeMode,
          home: SplashScreen(settings: settings),
        );
      },
    );
  }
}
