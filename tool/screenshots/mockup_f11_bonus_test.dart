// Review demo: the daily bonus popup (F11), mid-screen over home.
//
//   flutter test tool/screenshots/mockup_f11_bonus_test.dart
//   sh tool/screenshots/make_f11_bonus_demo.sh
//
// Mockup only. The REAL home screen (with the real coin chip) sits under a
// time-driven stand-in popup; each frame is one picture, joined by the
// script into an MP4 and a GIF.
//
// → screenshots/mockups/f11/bonus_demo_{light,dark}.{mp4,gif}
//   (frames in screenshots/mockups/f11/bonus/<mode>/)
//
// The "real" tests film the built popup (lib/economy/daily_bonus_popup.dart)
// over the real home screen with a fresh wallet, Collect tapped by the test:
// → screenshots/mockups/f11/bonus_real_{light,dark}.{mp4,gif}
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/economy/coin_widgets.dart';
import 'package:ludo_snake_ladder/economy/reward_rules.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const double _fps = 25;
const double _seconds = 5.4;
const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _before = 290;
const _day = 2;
final _amount = RewardRules.dailyBonus(_day); // 25

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

/// 0 → 1 across [start, start + len] seconds.
double _seg(double t, double start, double len) =>
    ((t - start) / len).clamp(0.0, 1.0);

// Timeline (seconds).
const _tapAt = 2.9; // Collect is tapped
const _flyStart = 3.05;
const _flyLen = 0.75;

class _Frame extends StatelessWidget {
  final double t;
  const _Frame(this.t);

  @override
  Widget build(BuildContext context) {
    // The chip under the popup counts up as the coins land.
    final land = _seg(t, _flyStart + 0.45, 0.6);
    final coins = _before + (_amount * Curves.easeOut.transform(land)).round();
    final bump = land > 0 && land < 1 ? math.sin(land * math.pi) : 0.0;
    final scrim = t < _tapAt
        ? _seg(t, 0, 0.3)
        : 1 - _seg(t, _tapAt + 0.05, 0.45);
    return Stack(children: [
      Positioned.fill(
        child: WalletScope(
          wallet: WalletController(
              coins: coins, lastDaily: DateTime.now(), streak: _day),
          child: HomeScreen(settings: SettingsController()),
        ),
      ),
      // A gold glow round the chip while it counts.
      if (bump > 0)
        Positioned(
          left: 4,
          top: _pad.top,
          child: IgnorePointer(
            child: Container(
              width: 110,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: CoinColors.gold.withValues(alpha: 0.6 * bump),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ),
        ),
      if (scrim > 0)
        Positioned.fill(
          child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.6 * scrim)),
        ),
      if (t < _tapAt + 0.5) _Popup(t),
      for (var i = 0; i < 8; i++) _FlyingCoin(t, i),
    ]);
  }
}

class _Popup extends StatelessWidget {
  final double t;
  const _Popup(this.t);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final inT = _seg(t, 0.15, 0.55);
    final outT = _seg(t, _tapAt + 0.05, 0.4);
    final scale = Curves.easeOutBack.transform(inT) * (1 - 0.25 * outT);
    final opacity = (inT * 2).clamp(0.0, 1.0) * (1 - outT);
    // Count-up after the coin lands.
    final count = (_amount *
            Curves.easeOutCubic.transform(_seg(t, 1.0, 0.8)))
        .round();
    final pressed = t >= _tapAt - 0.12 && t < _tapAt + 0.05;
    final btnIn = _seg(t, 1.7, 0.35);
    return Center(
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: 0.6 + 0.4 * scale,
          child: SizedBox(
            width: 312,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                margin: const EdgeInsets.only(top: 70),
                padding: const EdgeInsets.fromLTRB(18, 92, 18, 18),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: CoinColors.gold.withValues(alpha: 0.7), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: CoinColors.gold.withValues(alpha: 0.35),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('DAILY BONUS',
                      style: _t(13, FontWeight.w900, const Color(0xFFC98A06))
                          .copyWith(letterSpacing: 2.5)),
                  const SizedBox(height: 4),
                  Text('+$count',
                      style: _t(54, FontWeight.w900, p.ink)
                          .copyWith(height: 1.05)),
                  Text('coins',
                      style: _t(16, FontWeight.w700, p.inkSoft)),
                  const SizedBox(height: 16),
                  _Streak(t),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: _seg(t, 1.5, 0.3),
                    child: Text(
                        'Day $_day in a row! Tomorrow: '
                        '+${RewardRules.dailyBonus(_day + 1)}',
                        style: _t(13, FontWeight.w600, p.inkSoft)),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: btnIn,
                    child: Transform.scale(
                      scale: pressed ? 0.95 : 1,
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: pressed
                              ? const Color(0xFFD99A12)
                              : CoinColors.gold,
                          borderRadius: AppRadii.buttonRadius,
                        ),
                        child: Text('Collect',
                            style: _t(18, FontWeight.w900, CoinColors.onGold)),
                      ),
                    ),
                  ),
                ]),
              ),
              // Rays + the coin, half out of the card's top.
              Positioned(
                left: 0,
                right: 0,
                top: -10,
                child: SizedBox(
                  height: 170,
                  child: Stack(alignment: Alignment.center, children: [
                    Opacity(
                      opacity: _seg(t, 0.45, 0.4),
                      child: Transform.rotate(
                        angle: t * 0.5,
                        child: const CustomPaint(
                            size: Size.square(230), painter: _Rays()),
                      ),
                    ),
                    _BigCoin(t),
                    for (var i = 0; i < 6; i++) _Sparkle(t, i),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The coin drops in with a bounce and flips (spinning on its upright axis)
/// until it settles face-on.
class _BigCoin extends StatelessWidget {
  final double t;
  const _BigCoin(this.t);

  @override
  Widget build(BuildContext context) {
    final u = _seg(t, 0.35, 0.9);
    final pop = Curves.elasticOut.transform(_seg(t, 0.35, 0.8));
    final turns = 2.5 * (1 - math.pow(1 - u, 3)); // eases to a stop
    final flip = math.cos(turns * 2 * math.pi).abs().clamp(0.08, 1.0);
    return Transform.scale(
      scale: pop,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(flip.toDouble(), 1, 1),
        child: const CoinIcon(size: 112),
      ),
    );
  }
}

class _Rays extends CustomPainter {
  const _Rays();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xFFFFE27A).withValues(alpha: 0.9),
        const Color(0xFFFFE27A).withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: c, radius: r));
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - 0.09), c.dy + r * math.sin(a - 0.09))
        ..lineTo(c.dx + r * math.cos(a + 0.09), c.dy + r * math.sin(a + 0.09))
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Small four-point twinkles round the coin.
class _Sparkle extends StatelessWidget {
  final double t;
  final int i;
  const _Sparkle(this.t, this.i);

  @override
  Widget build(BuildContext context) {
    final a = i * math.pi / 3 + 0.4;
    final start = 0.9 + i * 0.12;
    final phase = ((t - start) * 1.3) % 1.0;
    if (t < start) return const SizedBox.shrink();
    final s = math.sin(phase * math.pi);
    return Transform.translate(
      offset: Offset(math.cos(a) * 80, math.sin(a) * 62),
      child: Transform.rotate(
        angle: phase * 1.5,
        child: Icon(Icons.auto_awesome,
            size: 14 + 10 * s,
            color: const Color(0xFFFFD54F).withValues(alpha: s)),
      ),
    );
  }
}

/// Seven days: past ones ticked, today glowing, the rest waiting.
class _Streak extends StatelessWidget {
  final double t;
  const _Streak(this.t);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final glow = 0.5 + 0.5 * math.sin(t * 6);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var d = 1; d <= 7; d++)
          Builder(builder: (context) {
            final pop = Curves.easeOutBack
                .transform(_seg(t, 1.0 + d * 0.06, 0.3));
            final past = d < _day;
            final today = d == _day;
            return Transform.scale(
              scale: pop,
              child: Container(
                width: 36,
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: past
                      ? CoinColors.gold.withValues(alpha: 0.85)
                      : today
                          ? CoinColors.gold.withValues(alpha: 0.22)
                          : p.paperDeep,
                  borderRadius: BorderRadius.circular(10),
                  border: today
                      ? Border.all(color: CoinColors.gold, width: 2)
                      : null,
                  boxShadow: today
                      ? [
                          BoxShadow(
                            color: CoinColors.gold
                                .withValues(alpha: 0.35 + 0.35 * glow),
                            blurRadius: 10,
                          )
                        ]
                      : null,
                ),
                child: Column(children: [
                  Text('D$d',
                      style: _t(10, FontWeight.w800,
                          past ? CoinColors.onGold : p.inkSoft)),
                  const SizedBox(height: 2),
                  past
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: CoinColors.onGold)
                      : Text('${RewardRules.dailyBonus(d)}',
                          style: _t(12, FontWeight.w900,
                              today ? p.ink : p.inkSoft)),
                ]),
              ),
            );
          }),
      ],
    );
  }
}

/// After Collect: coins arc from the popup's centre to the home chip.
class _FlyingCoin extends StatelessWidget {
  final double t;
  final int i;
  const _FlyingCoin(this.t, this.i);

  @override
  Widget build(BuildContext context) {
    final u = _seg(t, _flyStart + i * 0.05, _flyLen);
    if (u <= 0 || u >= 1) return const SizedBox.shrink();
    final e = Curves.easeInOutCubic.transform(u);
    final from = Offset(_phone.width / 2 + (i - 3.5) * 9,
        _phone.height / 2 + 40 + (i % 3) * 6);
    final to = Offset(14 + 16, _pad.top + 10 + 16);
    final ctrl = Offset(from.dx + 60 - i * 14, from.dy - 220 - i * 8);
    // Quadratic Bézier.
    final pos = from * ((1 - e) * (1 - e)) +
        ctrl * (2 * (1 - e) * e) +
        to * (e * e);
    final size = 30 - 12 * e;
    return Positioned(
      left: pos.dx - size / 2,
      top: pos.dy - size / 2,
      child: CoinIcon(size: size),
    );
  }
}

// ---------------------------------------------------------------------------

Directory _materialFontsDir() {
  final candidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final root?)
      '$root/bin/cache/artifacts/material_fonts',
  ];
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    dir = dir.parent;
  }
  for (final path in candidates) {
    if (Directory(path).existsSync()) return Directory(path);
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  Future<ByteData> read(String path) async =>
      ByteData.view((await File(path).readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI']) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('${dir.path}/roboto-$w.ttf'));
    }
    await roboto.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('${dir.path}/materialicons-regular.otf')))
      .load();
}

DateTime _yesterday() => DateTime.now().subtract(const Duration(days: 1));

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final b in Brightness.values) {
    testWidgets('real popup frames ${b.name}', (tester) async {
      debugDisableShadows = false;
      try {
        tester.view.physicalSize = _phone * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        HomeScreen.debugResetIntro();
        final outDir = Directory('${Directory.current.path}'
            '/screenshots/mockups/f11/bonus_real/${b.name}');
        outDir.createSync(recursive: true);
        for (final f in outDir.listSync().whereType<File>()) {
          if (f.path.endsWith('.png')) f.deleteSync();
        }
        final key = GlobalKey();
        final settings = SettingsController();
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: SettingsScope(
            settings: settings,
            child: WalletScope(
              wallet: WalletController(
                  coins: _before, lastDaily: _yesterday(), streak: _day - 1),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.build(b),
                home: MediaQuery(
                  data: const MediaQueryData(
                      size: _phone, padding: _pad, viewPadding: _pad),
                  child: HomeScreen(settings: settings),
                ),
              ),
            ),
          ),
        ));
        // Skip the home intro; film from just before the popup opens.
        await tester.pump(const Duration(milliseconds: 2100));
        const frames = 6 * 25;
        for (var i = 0; i < frames; i++) {
          if (i == 25 * 3) {
            await tester.tap(find.byKey(const ValueKey('daily-collect')));
          }
          await tester.pump(const Duration(milliseconds: 40));
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1.5);
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${outDir.path}/f_${i.toString().padLeft(3, '0')}.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
        print('real ${b.name}: $frames frames → ${outDir.path}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      } finally {
        debugDisableShadows = true;
      }
    });

    testWidgets('bonus frames ${b.name}', (tester) async {
      debugDisableShadows = false;
      try {
        tester.view.physicalSize = _phone * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final outDir = Directory(
            '${Directory.current.path}/screenshots/mockups/f11/bonus/${b.name}');
        outDir.createSync(recursive: true);
        for (final f in outDir.listSync().whereType<File>()) {
          if (f.path.endsWith('.png')) f.deleteSync();
        }
        final key = GlobalKey();
        final frames = (_seconds * _fps).round();
        for (var i = 0; i < frames; i++) {
          final t = i / _fps;
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(b),
              home: MediaQuery(
                data: const MediaQueryData(
                    size: _phone,
                    padding: _pad,
                    viewPadding: _pad,
                    disableAnimations: true),
                child: Material(type: MaterialType.transparency, child: _Frame(t)),
              ),
            ),
          ));
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1.5);
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${outDir.path}/f_${i.toString().padLeft(3, '0')}.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
        print('${b.name}: $frames frames → ${outDir.path}');
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
