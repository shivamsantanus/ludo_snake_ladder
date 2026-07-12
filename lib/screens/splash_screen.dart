import 'package:flutter/material.dart';

import '../core/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/game_dock.dart';
import 'home_screen.dart';

/// Branded launch screen: the dice mark pops in and the wordmark fades up,
/// then it hands off to the home screen. Backed onto the native launch
/// background (same paper + dice), so the boot is one continuous brand moment
/// with no white flash.
class SplashScreen extends StatefulWidget {
  final SettingsController settings;

  const SplashScreen({super.key, required this.settings});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )
      ..forward()
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _goHome();
        }
      });
  }

  Future<void> _goHome() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => HomeScreen(settings: widget.settings),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.65, curve: Curves.elasticOut),
    );
    final textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 1, curve: Curves.easeOut),
    );

    return Scaffold(
      body: PaperBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: scale,
                child: const _DieMark(),
              ),
              const SizedBox(height: 22),
              FadeTransition(
                opacity: textFade,
                child: Text(
                  'Board Games',
                  style: AppTextStyles.display
                      .copyWith(fontSize: 34, color: context.palette.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The amber rounded die with a five-pip face — the app's brand mark.
class _DieMark extends StatelessWidget {
  const _DieMark();

  @override
  Widget build(BuildContext context) {
    Widget pip() => Container(
          width: 13,
          height: 13,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        );
    return Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDeep],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: kSoftShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [pip(), pip()],
            ),
            Center(child: pip()),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [pip(), pip()],
            ),
          ],
        ),
      ),
    );
  }
}
