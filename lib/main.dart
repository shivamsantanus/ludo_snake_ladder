import 'package:flutter/material.dart';

import 'core/ads_service.dart';
import 'core/audio_service.dart';
import 'core/haptics_service.dart';
import 'core/music_service.dart';
import 'core/settings_controller.dart';
import 'economy/wallet_controller.dart';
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
  MusicService.instance.configure(settings);
  // Coins and owned items (F11). On its first run the wallet keeps whatever
  // is equipped (everything was free before); then anything equipped that
  // isn't owned goes back to the free default.
  final wallet = await WalletController.load(
      equipped: [settings.boardThemeId, settings.backdropId]);
  settings.keepOwned(wallet.owns);
  // Fire-and-forget: gathers ad consent (Google's form for EEA/UK users), then
  // starts the Mobile Ads SDK on Android/iOS (no-op elsewhere). Not awaited:
  // the UI shouldn't wait on it, and banners load once ads are allowed.
  AdsService.instance.initialize();
  runApp(LudoSnakeLadderApp(settings: settings, wallet: wallet));
}

class LudoSnakeLadderApp extends StatelessWidget {
  final SettingsController settings;

  /// The coin wallet. Null (bare tests) leaves the coin UI out.
  final WalletController? wallet;

  const LudoSnakeLadderApp({super.key, required this.settings, this.wallet});

  @override
  Widget build(BuildContext context) {
    // The scope lets any screen (the game screens' settings gear) reach the
    // controller without it being passed down every route.
    final app = SettingsScope(
      settings: settings,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final board = settings.boardTheme;
          final tokens = settings.tokenSkin;
          final dice = settings.diceSkin;
          final look = settings.boardLook;
          final backdrop = settings.backdrop.skin;
          return MaterialApp(
            title: 'Ludo & Snakes and Ladders',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(Brightness.light,
                skin: board.skinFor(Brightness.light),
                tokens: tokens,
                dice: dice,
                look: look,
                backdrop: backdrop),
            darkTheme: AppTheme.build(Brightness.dark,
                skin: board.skinFor(Brightness.dark),
                tokens: tokens,
                dice: dice,
                look: look,
                backdrop: backdrop),
            themeMode: settings.themeMode,
            home: SplashScreen(settings: settings),
          );
        },
      ),
    );
    final wallet = this.wallet;
    return wallet == null ? app : WalletScope(wallet: wallet, child: app);
  }
}
