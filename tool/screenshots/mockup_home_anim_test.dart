// MOCKUP ONLY: animated demo of the chosen home screen (scattered floating
// pieces + opening animation + unified card style). Renders numbered PNG
// frames; tool/screenshots/make_home_demo.sh joins them into GIF/MP4.
// The layout is a stand-in copy of HomeScreen's look; no app code changes.
//
//   flutter test tool/screenshots/mockup_home_anim_test.dart
//
// Frames: screenshots/mockups/home/anim/{light,dark}/f_000.png …
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/theme/app_theme.dart';

const double _fps = 25;
const double _seconds = 5.2;

double _clamp01(double v) => v.clamp(0.0, 1.0).toDouble();

/// 0→1 progress of a segment [start, start+dur] at time t.
double _seg(double t, double start, double dur) => _clamp01((t - start) / dur);

// ---------------------------------------------------------------------------
// Background: scattered pieces, slowly floating upward.
// ---------------------------------------------------------------------------
class _Piece {
  final double x, y0, size, rot0, spin;
  final int kind; // 0 die, 1 token, 2 star
  final Color color;
  final double speed;
  _Piece(this.x, this.y0, this.size, this.rot0, this.spin, this.kind, this.color,
      this.speed);
}

List<_Piece> _pieces(Size size) {
  final rng = math.Random(11);
  const colors = [
    Color(0xFFE53935),
    Color(0xFF43A047),
    Color(0xFFFBC02D),
    Color(0xFF1E88E5),
    AppColors.primary,
  ];
  final out = <_Piece>[];
  const cols = 4, rows = 8;
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      out.add(_Piece(
        (c + 0.5 + (rng.nextDouble() - 0.5) * 0.8) * size.width / cols,
        (r + 0.5 + (rng.nextDouble() - 0.5) * 0.8) * size.height / rows,
        16 + rng.nextDouble() * 18,
        (rng.nextDouble() - 0.5) * 1.2,
        (rng.nextDouble() - 0.5) * 0.5, // rad/s
        rng.nextInt(3),
        colors[rng.nextInt(colors.length)],
        14 + rng.nextDouble() * 12, // px/s upward (demo: a bit faster than real)
      ));
    }
  }
  return out;
}

class _FloatPainter extends CustomPainter {
  final double t;
  final AppPalette p;
  final bool dark;
  _FloatPainter(this.t, this.p, this.dark);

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
          ).createShader(rect));
    final fade = Curves.easeOut.transform(_seg(t, 0.0, 0.8));
    final a = (dark ? 0.16 : 0.13) * fade;
    final wrapH = size.height + 60;
    for (final pc in _pieces(size)) {
      final y = ((pc.y0 - pc.speed * t + 30) % wrapH + wrapH) % wrapH - 30;
      final color = pc.color.withValues(alpha: a);
      final s = pc.size;
      canvas.save();
      canvas.translate(pc.x, y);
      canvas.rotate(pc.rot0 + pc.spin * t);
      switch (pc.kind) {
        case 0:
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: Offset.zero, width: s, height: s),
                  Radius.circular(s * 0.22)),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = color);
          for (final o in const [Offset(-.25, -.25), Offset(.25, .25), Offset(0, 0)]) {
            canvas.drawCircle(o * s, s * 0.08, Paint()..color = color);
          }
        case 1:
          canvas.drawCircle(Offset.zero, s * 0.45, Paint()..color = color);
          _star(canvas, Offset.zero, s * 0.25,
              (dark ? Colors.black : Colors.white).withValues(alpha: 0.5 * fade));
        default:
          _star(canvas, Offset.zero, s * 0.45, color);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FloatPainter old) => true;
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

// ---------------------------------------------------------------------------
// Logo die: drops in spinning, bounces, settles on 5.
// ---------------------------------------------------------------------------
class _LogoDie extends StatelessWidget {
  final double t;
  const _LogoDie(this.t);

  @override
  Widget build(BuildContext context) {
    final u = _seg(t, 0.1, 1.0);
    double y; // offset in px (negative = above)
    double sx = 1, sy = 1;
    if (u < 0.5) {
      final f = u / 0.5;
      y = -170 * (1 - f * f); // falls under "gravity"
    } else if (u < 0.75) {
      final f = (u - 0.5) / 0.25;
      y = -18 * math.sin(math.pi * f); // one bounce
      if (f < 0.25) {
        sy = 0.86 + 0.14 * (f / 0.25); // squash on landing
        sx = 1.1 - 0.1 * (f / 0.25);
      }
    } else {
      final f = (u - 0.75) / 0.25;
      y = -5 * math.sin(math.pi * f); // tiny settle bounce
    }
    final angle = math.pow(1 - _clamp01(u / 0.75), 2) * 3 * math.pi;
    final face = u < 0.62 ? ((u * 14).floor() % 6) + 1 : 5;
    final opacity = _clamp01(u * 6);
    final shadowScale = 0.4 + 0.6 * (1 - (-y / 170));

    return SizedBox(
      width: 100,
      height: 100,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Positioned(
          bottom: 0,
          child: Opacity(
            // The drop shadow only matters while it falls; gone once it lands.
            opacity: opacity * 0.9 * (1 - _seg(t, 0.95, 0.3)),
            child: Container(
              width: 64 * shadowScale,
              height: 12 * shadowScale,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                gradient: const RadialGradient(
                    colors: [Color(0x40000000), Color(0x00000000)]),
              ),
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, y - 6),
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scaleX: sx,
              scaleY: sy,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primary, AppColors.primaryDeep],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: kSoftShadow,
                  ),
                  padding: const EdgeInsets.all(14),
                  child: CustomPaint(painter: _Pips(face)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Pips extends CustomPainter {
  final int v;
  _Pips(this.v);
  static const _l = {
    1: [Offset(.5, .5)],
    2: [Offset(.12, .12), Offset(.88, .88)],
    3: [Offset(.12, .12), Offset(.5, .5), Offset(.88, .88)],
    4: [Offset(.12, .12), Offset(.88, .12), Offset(.12, .88), Offset(.88, .88)],
    5: [Offset(.12, .12), Offset(.88, .12), Offset(.5, .5), Offset(.12, .88), Offset(.88, .88)],
    6: [Offset(.12, .12), Offset(.88, .12), Offset(.12, .5), Offset(.88, .5), Offset(.12, .88), Offset(.88, .88)],
  };
  @override
  void paint(Canvas c, Size s) {
    for (final o in _l[v]!) {
      c.drawCircle(Offset(o.dx * s.width, o.dy * s.height), 5.5,
          Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Pips o) => o.v != v;
}

// ---------------------------------------------------------------------------
// Cards: ONE style for all three (motif tile, title, subtitle, play button).
// ---------------------------------------------------------------------------
class _Card extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final Widget motif;
  final Widget? tag;
  const _Card(this.title, this.subtitle, this.accent, this.motif, {this.tag});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: p.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      child: Row(children: [
        Container(
          width: 88,
          height: 96,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(AppRadii.card)),
          ),
          // A tag (e.g. PREVIEW) sits on the picture tile, so the title
          // never has to share its line with it.
          child: Stack(alignment: Alignment.center, children: [
            motif,
            if (tag != null) Positioned(bottom: 8, child: tag!),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: AppTextStyles.title.copyWith(color: p.ink)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: AppTextStyles.body
                        .copyWith(fontSize: 14, color: p.inkSoft)),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: const Icon(Icons.play_arrow_rounded,
                color: Colors.white, size: 26),
          ),
        ),
      ]),
    );
  }
}

Widget _ludoMotif() {
  Widget token(Color c) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      );
  return SizedBox(
    width: 46,
    height: 46,
    child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        token(AppColors.playerRed),
        token(AppColors.playerGreen)
      ]),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        token(AppColors.playerBlue),
        token(AppColors.playerAmber)
      ]),
    ]),
  );
}

class _SnlMotif extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rail = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(8, 2), const Offset(8, 44), rail);
    canvas.drawLine(const Offset(20, 2), const Offset(20, 44), rail);
    for (double y = 8; y <= 40; y += 9) {
      canvas.drawLine(Offset(8, y), Offset(20, y), rail);
    }
    final body = Paint()
      ..color = AppColors.playerGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(30, 44)
          ..cubicTo(44, 36, 26, 26, 38, 18)
          ..cubicTo(46, 12, 30, 8, 34, 3),
        body);
    canvas.drawCircle(const Offset(34, 4), 4, Paint()..color = AppColors.playerGreen);
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

// ---------------------------------------------------------------------------
// The whole screen at time t.
// ---------------------------------------------------------------------------
class _AnimatedHome extends StatelessWidget {
  final double t;
  final bool dark;
  const _AnimatedHome(this.t, this.dark);

  Widget _enter(double start, double dur, Widget child, {double dy = 18}) {
    final u = _seg(t, start, dur);
    final e = Curves.easeOutBack.transform(u);
    return Opacity(
      opacity: Curves.easeOut.transform(u),
      child: Transform.translate(offset: Offset(0, dy * (1 - e)), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomPaint(
        painter: _FloatPainter(t, p, dark),
        child: SafeArea(
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _LogoDie(t)),
                  const SizedBox(height: 10),
                  _enter(0.75, 0.45,
                      Text('Board Games',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineLarge)),
                  const SizedBox(height: 6),
                  _enter(0.9, 0.45,
                      Text('Grab a friend and roll the dice',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium)),
                  const Spacer(flex: 2),
                  _enter(1.05, 0.4,
                      Text('Choose a game',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: p.inkSoft))),
                  const SizedBox(height: 16),
                  _enter(1.15, 0.55,
                      _Card('Ludo', 'Race all four tokens home',
                          AppColors.primary, _ludoMotif()),
                      dy: 48),
                  const SizedBox(height: 16),
                  _enter(1.3, 0.55,
                      _Card('Snakes & Ladders', 'Climb ladders, dodge snakes',
                          AppColors.playerGreen,
                          CustomPaint(size: const Size(46, 46), painter: _SnlMotif())),
                      dy: 48),
                  const SizedBox(height: 16),
                  _enter(
                      1.45,
                      0.55,
                      _Card(
                        'Play online',
                        'Create a room, share the code',
                        AppColors.playerBlue,
                        const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: Icon(Icons.public_rounded,
                              color: AppColors.playerBlue, size: 34),
                        ),
                        tag: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1C9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text('PREVIEW',
                              style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: AppColors.primaryDeep)),
                        ),
                      ),
                      dy: 48),
                  const Spacer(),
                  _enter(1.7, 0.5,
                      Center(
                        child: Text('Pass-and-play or online · 2–4 players',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: p.inkSoft)),
                      )),
                ],
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: Opacity(
                opacity: _seg(t, 1.6, 0.4),
                child: IconButton(
                  onPressed: () {},
                  icon: Icon(Icons.settings_rounded, color: p.inkSoft),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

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
  setUpAll(_loadFonts);

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('home animation frames (${mode.name})', (tester) async {
      debugDisableShadows = false;
      try {
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2;
        const pad = FakeViewPadding(top: 48, bottom: 32);
        tester.view.padding = pad;
        tester.view.viewPadding = pad;
        addTearDown(tester.view.reset);

        final dark = mode == ThemeMode.dark;
        final outDir = Directory(
            '${Directory.current.path}/screenshots/mockups/home/anim/${mode.name}');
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
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: _AnimatedHome(t, dark),
            ),
          ));
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1.5);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${outDir.path}/f_${i.toString().padLeft(3, '0')}.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
        print('${mode.name}: $frames frames → ${outDir.path}');
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
