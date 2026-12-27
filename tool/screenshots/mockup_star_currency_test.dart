// Review render: replace the ₹ coin with a gold-star currency (R4, for a
// worldwide listing).
//
//   flutter test tool/screenshots/mockup_star_currency_test.dart
//
// Mockup only: every icon and chip here is a stand-in drawn in this file, so
// lib/ is untouched until the user picks one.
//
// writes screenshots/mockups/star_currency/options.png
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/economy/coin_widgets.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

/// A five-point star centred on [c], outer radius [r], inner [r] * [inner].
Path _star(Offset c, double r, {double inner = 0.48, double rotate = 0}) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final rad = i.isEven ? r : r * inner;
    final a = -math.pi / 2 + rotate + i * math.pi / 5;
    final p = c + Offset(math.cos(a) * rad, math.sin(a) * rad);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

/// The star split along its vertical axis: the right half a shade lighter,
/// the same flat two-tone look as the current coin.
void _twoToneStar(Canvas canvas, Path star, Rect box, Color base, Color light) {
  canvas.drawPath(star, Paint()..color = base);
  canvas.save();
  canvas.clipPath(star);
  canvas.drawRect(
      Rect.fromLTRB(box.center.dx, box.top, box.right, box.bottom),
      Paint()..color = light);
  canvas.restore();
}

// --- A: the same coin, a raised star instead of the ₹ ----------------------
class _CoinStarPainter extends CustomPainter {
  const _CoinStarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = Offset(s / 2, s / 2), r = s / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFF0A800));
    canvas.drawCircle(c, r * 0.94, Paint()..color = const Color(0xFFFFC928));
    final faceR = r * 0.76;
    canvas.drawCircle(
        c, faceR + r * 0.05, Paint()..color = const Color(0xFFE48F00));
    canvas.drawCircle(c, faceR, Paint()..color = const Color(0xFFF7A20C));
    canvas.save();
    canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: c, radius: faceR)));
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - faceR, c.dy - faceR)
        ..lineTo(c.dx + faceR, c.dy - faceR)
        ..lineTo(c.dx + faceR, c.dy + faceR * 0.35)
        ..lineTo(c.dx - faceR * 0.35, c.dy - faceR)
        ..close(),
      Paint()..color = const Color(0xFFFBB424),
    );
    canvas.restore();
    final sc = c + Offset(0, s * 0.02);
    canvas.drawPath(_star(sc + Offset(s * 0.025, s * 0.03), r * 0.52),
        Paint()..color = const Color(0xFFD27F00));
    canvas.drawPath(
        _star(sc, r * 0.52), Paint()..color = const Color(0xFFFFCE2E));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// --- B: a flat two-tone gold star -----------------------------------------
class _FlatStarPainter extends CustomPainter {
  const _FlatStarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = Offset(s / 2, s * 0.53), r = s * 0.5;
    final box = Offset.zero & size;
    final edge = _star(c, r, inner: 0.5);
    canvas.drawPath(
        edge,
        Paint()
          ..color = const Color(0xFFE48F00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.07
          ..strokeJoin = StrokeJoin.round);
    _twoToneStar(canvas, edge, box, const Color(0xFFF7A20C),
        const Color(0xFFFFC928));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// --- C: a chunky rounded star with a shine ---------------------------------
class _PuffyStarPainter extends CustomPainter {
  const _PuffyStarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = Offset(s / 2, s * 0.54), r = s * 0.44;
    final star = _star(c, r, inner: 0.56);
    final round = Paint()
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    // Thick rounded outline, then the fill, so the points come out soft.
    canvas.drawPath(
        star,
        Paint.from(round)
          ..color = const Color(0xFFD27F00)
          ..strokeWidth = s * 0.2);
    canvas.drawPath(
        star,
        Paint.from(round)
          ..color = const Color(0xFFFFC928)
          ..strokeWidth = s * 0.1);
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFC928));
    // Lower half a shade deeper.
    canvas.save();
    canvas.clipPath(star);
    canvas.drawRect(Rect.fromLTRB(0, c.dy + r * 0.1, s, s),
        Paint()..color = const Color(0xFFF7A20C));
    canvas.restore();
    // Shine on the upper-left arm.
    canvas.drawOval(
        Rect.fromCenter(
            center: c + Offset(-r * 0.32, -r * 0.18),
            width: s * 0.16,
            height: s * 0.09),
        Paint()..color = Colors.white.withValues(alpha: 0.75));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// --- D: a star medal (star on a round gold badge with a ribbon edge) -------
class _BadgeStarPainter extends CustomPainter {
  const _BadgeStarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = Offset(s / 2, s / 2), r = s / 2;
    // Saw-tooth edge.
    final teeth = Path();
    const n = 16;
    for (var i = 0; i < n * 2; i++) {
      final rad = i.isEven ? r : r * 0.88;
      final a = i * math.pi / n;
      final p = c + Offset(math.cos(a) * rad, math.sin(a) * rad);
      i == 0 ? teeth.moveTo(p.dx, p.dy) : teeth.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(teeth..close(), Paint()..color = const Color(0xFFF0A800));
    canvas.drawCircle(c, r * 0.8, Paint()..color = const Color(0xFFFFC928));
    canvas.drawCircle(c, r * 0.68, Paint()..color = const Color(0xFFE48F00));
    final box = Rect.fromCircle(center: c, radius: r);
    _twoToneStar(canvas, _star(c + Offset(0, s * 0.02), r * 0.6, inner: 0.47),
        box, const Color(0xFFFFE07A), const Color(0xFFFFF1B8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Option {
  final String letter, name, note, unit;
  final CustomPainter? painter;
  const _Option(this.letter, this.name, this.note, this.unit, this.painter);
}

const _options = [
  _Option('Now', 'Gold coin with ₹', 'as built (F11)', 'coins', null),
  _Option('A', 'Gold coin with a star', 'same coin, ₹ → star; still "coins"',
      'coins', _CoinStarPainter()),
  _Option('B', 'Flat gold star', 'two-tone like the coin; "stars"', 'stars',
      _FlatStarPainter()),
  _Option('C', 'Chunky star with a shine', 'rounded, playful; "stars"',
      'stars', _PuffyStarPainter()),
  _Option('D', 'Star medal', 'star on a gold badge; "stars"', 'stars',
      _BadgeStarPainter()),
];

Widget _icon(_Option o, double size) => o.painter == null
    ? CoinIcon(size: size)
    : CustomPaint(size: Size.square(size), painter: o.painter);

Widget _row(_Option o, Brightness b) => Theme(
      data: AppTheme.build(b),
      child: Builder(builder: (context) {
        final p = context.palette;
        return Container(
          color: p.paper,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: 210,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${o.letter} · ${o.name}',
                        style: _t(16, FontWeight.w900, p.ink)),
                    const SizedBox(height: 4),
                    Text(o.note, style: _t(12, FontWeight.w600, p.inkSoft)),
                  ]),
            ),
            for (final s in [96.0, 40.0, 22.0, 16.0]) ...[
              Column(mainAxisSize: MainAxisSize.min, children: [
                _icon(o, s),
                const SizedBox(height: 6),
                Text('${s.toInt()}', style: _t(10, FontWeight.w600, p.inkSoft)),
              ]),
              const SizedBox(width: 22),
            ],
            // Home chip.
            Container(
              padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: CoinColors.gold.withValues(alpha: 0.7), width: 1.4),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _icon(o, 22),
                const SizedBox(width: 6),
                Text('290', style: _t(15, FontWeight.w800, p.ink)),
              ]),
            ),
            const SizedBox(width: 20),
            // Shop price button.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                  color: CoinColors.gold,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Buy ', style: _t(14, FontWeight.w800, CoinColors.onGold)),
                _icon(o, 16),
                const SizedBox(width: 4),
                Text('250',
                    style: _t(14, FontWeight.w800, CoinColors.onGold)),
              ]),
            ),
            const SizedBox(width: 20),
            // Results line.
            Row(mainAxisSize: MainAxisSize.min, children: [
              _icon(o, 30),
              const SizedBox(width: 8),
              Text('+35 ${o.unit}', style: _t(24, FontWeight.w900, p.ink)),
            ]),
          ]),
        );
      }),
    );

Future<void> _loadFonts() async {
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
  final fonts = candidates.firstWhere((p) => Directory(p).existsSync());
  Future<ByteData> read(String path) async =>
      ByteData.view((await File(path).readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('$fonts/roboto-$w.ttf'));
  }
  await roboto.load();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('star currency options', (t) async {
    t.view.physicalSize = const Size(1320, 1600) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Material(
          color: const Color(0xFFEDE8DF),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                    'Currency for a worldwide release — sizes, home chip, '
                    'shop button, results line (light, then dark)',
                    style: _t(20, FontWeight.w900, const Color(0xFF2B2622))),
              ),
              for (final o in _options) _row(o, Brightness.light),
              const SizedBox(height: 12),
              for (final o in _options) _row(o, Brightness.dark),
            ],
          ),
        ),
      ),
    ));
    await t.pump();
    await t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final out = '${Directory.current.path}/screenshots/mockups/'
          'star_currency/options.png';
      File(out)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
      print('wrote $out');
    });
  });
}

