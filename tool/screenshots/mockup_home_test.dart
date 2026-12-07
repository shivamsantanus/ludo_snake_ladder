// ignore_for_file: invalid_use_of_visible_for_testing_member
// MOCKUP ONLY: home-screen background options. The REAL HomeScreen is
// rendered on top (its paper colours are made transparent through a theme
// override), so only the background behind it is mocked. No app code changes.
//
//   flutter test tool/screenshots/mockup_home_test.dart
//
// Output: screenshots/mockups/home/{light,dark}/*.png
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _red = Color(0xFFE53935);
const _green = Color(0xFF43A047);
const _yellow = Color(0xFFFBC02D);
const _blue = Color(0xFF1E88E5);
const _four = [_red, _green, _yellow, _blue];

enum _Bg { current, scattered, corners, blobs, boardPeek }

const _files = {
  _Bg.current: 'home_0_current',
  _Bg.scattered: 'home_1_scattered_pieces',
  _Bg.corners: 'home_2_colour_corners',
  _Bg.blobs: 'home_3_glow_blobs',
  _Bg.boardPeek: 'home_4_board_peek',
};

class _HomeBgPainter extends CustomPainter {
  final _Bg kind;
  final AppPalette p;
  final bool dark;
  _HomeBgPainter(this.kind, this.p, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.paper, p.paperDeep],
        ).createShader(rect),
    );
    switch (kind) {
      case _Bg.current:
        return;
      case _Bg.scattered:
        _scattered(canvas, size);
      case _Bg.corners:
        _corners(canvas, size);
      case _Bg.blobs:
        _blobs(canvas, size);
      case _Bg.boardPeek:
        _boardPeek(canvas, size);
    }
  }

  // 1. Faint dice / tokens / stars scattered across the page.
  void _scattered(Canvas canvas, Size size) {
    final rng = math.Random(11);
    final a = dark ? 0.16 : 0.13;
    // A loose grid with jitter so pieces spread evenly without clumping.
    const cols = 4, rows = 8;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final x = (c + 0.5 + (rng.nextDouble() - 0.5) * 0.8) * size.width / cols;
        final y = (r + 0.5 + (rng.nextDouble() - 0.5) * 0.8) * size.height / rows;
        final s = 16 + rng.nextDouble() * 18;
        final color = (_four + [AppColors.primary])[rng.nextInt(5)].withValues(alpha: a);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate((rng.nextDouble() - 0.5) * 1.2);
        switch (rng.nextInt(3)) {
          case 0: // die outline with pips
            final rr = RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: s, height: s),
                Radius.circular(s * 0.22));
            canvas.drawRRect(rr, Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = color);
            for (final o in const [Offset(-.25, -.25), Offset(.25, .25), Offset(0, 0)]) {
              canvas.drawCircle(o * s, s * 0.08, Paint()..color = color);
            }
          case 1: // token
            canvas.drawCircle(Offset.zero, s * 0.45, Paint()..color = color);
            _star(canvas, Offset.zero, s * 0.25,
                (dark ? Colors.black : Colors.white).withValues(alpha: 0.5));
          default: // star
            _star(canvas, Offset.zero, s * 0.45, color);
        }
        canvas.restore();
      }
    }
  }

  // 2. The four Ludo colours as soft quarter-discs in the corners.
  void _corners(Canvas canvas, Size size) {
    final a = dark ? 0.32 : 0.22;
    final rad = size.width * 0.55;
    final spots = [
      (Offset.zero, _red),
      (Offset(size.width, 0), _green),
      (Offset(0, size.height), _blue),
      (Offset(size.width, size.height), _yellow),
    ];
    for (final (o, c) in spots) {
      canvas.drawCircle(o, rad, Paint()..color = c.withValues(alpha: a));
      canvas.drawCircle(o, rad * 0.72, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = (dark ? Colors.white : Colors.white).withValues(alpha: dark ? 0.08 : 0.5));
      // Token slots like a yard.
      final dir = Offset(o.dx == 0 ? 1 : -1, o.dy == 0 ? 1 : -1);
      for (final d in const [Offset(0.18, 0.40), Offset(0.40, 0.18)]) {
        canvas.drawCircle(o + Offset(d.dx * dir.dx, d.dy * dir.dy) * rad, 13,
            Paint()..color = c.withValues(alpha: a + 0.12));
      }
    }
  }

  // 3. Soft blurred colour glows.
  void _blobs(Canvas canvas, Size size) {
    final a = dark ? 0.30 : 0.30;
    final w = size.width, h = size.height;
    final spots = [
      (Offset(w * 0.05, h * 0.12), _red, w * 0.55),
      (Offset(w * 1.0, h * 0.05), _yellow, w * 0.5),
      (Offset(w * 0.95, h * 0.62), _blue, w * 0.6),
      (Offset(w * 0.0, h * 0.85), _green, w * 0.55),
    ];
    for (final (o, c, r) in spots) {
      canvas.drawCircle(
          o,
          r,
          Paint()
            ..color = c.withValues(alpha: a)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70));
    }
  }

  // 4. A big faded, tilted Ludo board peeking from the bottom-right.
  void _boardPeek(Canvas canvas, Size size) {
    final side = size.width * 1.25;
    final cell = side / 15;
    canvas.save();
    canvas.translate(size.width * 0.62, size.height * 0.78);
    canvas.rotate(-0.28);
    canvas.translate(-side / 2, -side / 2);
    final a = dark ? 0.18 : 0.14;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = p.ink.withValues(alpha: a * 0.9);
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        final inV = col >= 6 && col <= 8, inH = row >= 6 && row <= 8;
        if ((inV || inH) && !(inV && inH)) {
          canvas.drawRect(Rect.fromLTWH(col * cell, row * cell, cell, cell), line);
        }
      }
    }
    final yards = [(0, 0, _red), (0, 9, _green), (9, 9, _yellow), (9, 0, _blue)];
    for (final (r0, c0, c) in yards) {
      final rr = RRect.fromRectAndRadius(
          Rect.fromLTWH(c0 * cell, r0 * cell, 6 * cell, 6 * cell),
          Radius.circular(cell * 0.6));
      canvas.drawRRect(rr, Paint()..color = c.withValues(alpha: a));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH((c0 + 1) * cell, (r0 + 1) * cell, 4 * cell, 4 * cell),
              Radius.circular(cell * 0.5)),
          Paint()..color = p.paper.withValues(alpha: 0.6));
    }
    for (var i = 1; i <= 5; i++) {
      canvas.drawRect(Rect.fromLTWH(i * cell, 7 * cell, cell, cell),
          Paint()..color = _red.withValues(alpha: a));
      canvas.drawRect(Rect.fromLTWH(7 * cell, i * cell, cell, cell),
          Paint()..color = _green.withValues(alpha: a));
      canvas.drawRect(Rect.fromLTWH((14 - i) * cell, 7 * cell, cell, cell),
          Paint()..color = _yellow.withValues(alpha: a));
      canvas.drawRect(Rect.fromLTWH(7 * cell, (14 - i) * cell, cell, cell),
          Paint()..color = _blue.withValues(alpha: a));
    }
    canvas.restore();
  }

  void _star(Canvas canvas, Offset c, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? radius : radius * 0.42;
      final ang = -math.pi / 2 + i * math.pi / 5;
      final pt = c + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HomeBgPainter old) => old.kind != kind || old.dark != dark;
}

/// The app theme with transparent paper, so the mock background shows
/// through the real HomeScreen.
ThemeData _seeThrough(ThemeData base, AppPalette p) => base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      extensions: [
        p.copyWith(paper: Colors.transparent, paperDeep: Colors.transparent)
      ],
    );

// ---------------------------------------------------------------------------
Directory _fontsDir() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    for (final p in ['material_fonts', 'artifacts/material_fonts']) {
      final d = Directory('${dir.path}/$p');
      if (d.existsSync()) return d;
    }
    dir = dir.parent;
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _fontsDir();
  Future<ByteData> read(String n) async =>
      ByteData.view((await File('${dir.path}/$n').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf')))
      .load();
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final bg in _Bg.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${_files[bg]} (${mode.name})', (tester) async {
        debugDisableShadows = false;
        try {
          tester.view.physicalSize = const Size(720, 1600);
          tester.view.devicePixelRatio = 2;
          const pad = FakeViewPadding(top: 48, bottom: 32);
          tester.view.padding = pad;
          tester.view.viewPadding = pad;
          addTearDown(tester.view.reset);

          final dark = mode == ThemeMode.dark;
          final palette = dark ? AppPalette.dark : AppPalette.light;
          final base = dark ? AppTheme.dark : AppTheme.light;
          final key = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: _seeThrough(base, palette),
              builder: (context, child) => Stack(children: [
                Positioned.fill(
                  child: CustomPaint(painter: _HomeBgPainter(bg, palette, dark)),
                ),
                // The real cards still need their real surface colour.
                Theme(
                  data: Theme.of(context).copyWith(
                    extensions: [
                      palette.copyWith(
                          paper: Colors.transparent,
                          paperDeep: Colors.transparent),
                    ],
                  ),
                  child: child!,
                ),
              ]),
              home: HomeScreen(settings: SettingsController(themeMode: mode)),
            ),
          ));
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 800));
          await expectLater(
              find.byKey(key),
              matchesGoldenFile(
                  '../../screenshots/mockups/home/${mode.name}/${_files[bg]}.png'));
          await tester.pumpWidget(const SizedBox());
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
