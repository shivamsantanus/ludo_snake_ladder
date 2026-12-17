import 'dart:math' as math;

import 'package:flutter/material.dart';

/// What a theme's boards are made of (F22): the picture under the squares and
/// the frame round them, on both games. Each [BoardSkin] names one, and paints
/// its squares see-through enough to let it show.
///
/// These are still pictures. They are detailed, so paint them through
/// `StillPaint`, which draws them once and keeps the image. (Moving water and
/// lights wait until a phone test shows they're smooth.)
enum BoardSurface {
  /// Classic: ivory card printed with faint game marks, gold-lined frame.
  card(Color(0xFFF8EFD9)),

  /// Classic in dark mode: the same card in charcoal.
  cardNight(Color(0xFF2B261F)),

  /// Wood: planks in dappled sunlight, a carved frame with brass screws.
  planks(Color(0xFFC68C52)),

  /// Neon: a circuit board with lit traces, a frame of two neon tubes.
  circuit(Color(0xFF131937)),

  /// Candy: pink icing with sprinkles, a candy-cane frame.
  icing(Color(0xFFFFB0CF)),

  /// Ocean: clear water with fish under it, a beach for a frame.
  sea(Color(0xFF2FAFD2));

  /// Its overall colour, where the picture would be too small to read.
  final Color base;

  const BoardSurface(this.base);

  /// The frame's width round a board [side] wide. It is drawn OUTSIDE the
  /// board, in the page's margin (12 at the sides, 10 to the player cards), so
  /// the squares keep their size.
  static double rimFor(double side) => math.min(8.0, side * 0.024);

  /// Corner radius of the board inside the frame, and of the frame.
  static const double boardRadius = 5;
  static double frameRadius(double side) => 18 * rimFor(side) / _frameRim;

  /// Paints the picture over [size].
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 10, size.height / 10);
    switch (this) {
      case card:
        _paper(canvas, base, const Color(0x40B98B3A));
      case cardNight:
        _paper(canvas, base, const Color(0x33E0B13A));
      case planks:
        _planks(canvas);
      case circuit:
        _circuit(canvas);
      case icing:
        _frosting(canvas);
      case sea:
        _sea(canvas);
    }
    canvas.restore();
  }

  /// Paints the frame round a board [side] wide at the origin.
  void paintFrame(Canvas canvas, double side) {
    final rim = rimFor(side), k = rim / _frameRim;
    if (k <= 0) return;
    canvas.save();
    canvas.scale(k);
    final inner = Rect.fromLTWH(0, 0, side / k, side / k);
    _frame(canvas, this, inner.inflate(_frameRim), inner);
    canvas.restore();
  }

  /// Whether [paintOver] draws anything.
  bool get hasOver => this == sea;

  /// Paints what lies over a Ludo board's yards but under its tokens: the
  /// sea's light, as the yards themselves have to stay nearly solid to keep
  /// their colours (blue water turns red mauve and yellow olive).
  void paintOver(Canvas canvas, Size size) {
    if (!hasOver) return;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(boardRadius)));
    canvas.scale(size.width / 10, size.height / 10);
    final net = _lightNet();
    canvas.drawPath(net, _stroke(const Color(0x1AFFFFFF), 0.2));
    canvas.drawPath(net, _stroke(const Color(0x38FFFFFF), 0.05));
    canvas.restore();
  }
}

/// The rim [_frame] is drawn for.
const double _frameRim = 15;

/// The surfaces are drawn in a 10 x 10 space.
const _board = Rect.fromLTWH(0, 0, 10, 10);

/// The moment the pictures are caught at: how far the fish and the lights have
/// gone (0-1), and the waves' phase.
const double _drift = 0.15;
double _ph([int k = 1]) => 2 * math.pi * k * _drift;

Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;
Color _a(Color c, double alpha) => c.withValues(alpha: alpha.clamp(0.0, 1.0));
Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

Path _star(Offset c, double r,
        {double turn = 0, int points = 5, double k = 0.42}) =>
    Path()
      ..addPolygon([
        for (var i = 0; i < points * 2; i++)
          c +
              Offset(math.cos(turn - math.pi / 2 + i * math.pi / points),
                      math.sin(turn - math.pi / 2 + i * math.pi / points)) *
                  (i.isEven ? r : r * k)
      ], true);

const _sprinkle = [
  Color(0xFFFF6F9F),
  Color(0xFFFFC93C),
  Color(0xFF6FD3B5),
  Color(0xFF7FB2FF),
  Color(0xFFB98CFF),
  Color(0xFFFFFFFF),
];

/// [card] printed with faint game marks in [ink].
void _paper(Canvas canvas, Color card, Color ink) {
  canvas.drawRect(_board, _fill(card));
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      final o = Offset(x * 1.3 + (y.isOdd ? 0.65 : 0) + 0.3, y * 1.3 + 0.45);
      switch ((x + y * 3) % 4) {
        case 0:
          canvas.drawPath(_star(o, 0.2), _fill(ink));
        case 1:
          canvas.drawCircle(o, 0.15, _stroke(ink, 0.045));
        case 2:
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCircle(center: o, radius: 0.16),
                  const Radius.circular(0.05)),
              _stroke(ink, 0.045));
          canvas.drawCircle(o, 0.04, _fill(ink));
        default:
          canvas.drawPath(
              Path()
                ..addPolygon([
                  o + const Offset(0, -0.18),
                  o + const Offset(0.16, 0),
                  o + const Offset(0, 0.18),
                  o + const Offset(-0.16, 0),
                ], true),
              _fill(ink));
      }
    }
  }
}

/// Warm planks under dappled sunlight.
void _planks(Canvas canvas) {
  const tones = [
    Color(0xFFC98F55),
    Color(0xFFB97B43),
    Color(0xFFD29C63),
    Color(0xFFB17139),
    Color(0xFFC68849)
  ];
  final rng = math.Random(5);
  for (var i = 0; i < 5; i++) {
    final r = Rect.fromLTWH(0, i * 2.0, 10, 2);
    canvas.drawRect(r, _fill(tones[i]));
    canvas.save();
    canvas.clipRect(r);
    final knot =
        Offset(1 + rng.nextDouble() * 8, r.top + 0.6 + rng.nextDouble() * 0.8);
    for (var g = 0; g < 11; g++) {
      final y = r.top + 0.1 + g * 0.18;
      final seed = rng.nextDouble() * 6;
      canvas.drawPath(
          Path()
            ..addPolygon([
              for (var x = 0.0; x <= 10.1; x += 0.2)
                () {
                  // The grain bends round the knot.
                  final d = Offset(x - knot.dx, (y - knot.dy) * 2.2);
                  final bend = 0.34 * math.exp(-d.distanceSquared / 0.8);
                  return Offset(
                      x,
                      y +
                          0.04 * math.sin(x * 0.9 + seed) +
                          (y < knot.dy ? -bend : bend));
                }()
            ], false),
          _stroke(const Color(0x556B3F1B), 0.03 + 0.02 * rng.nextDouble()));
    }
    canvas.drawOval(Rect.fromCenter(center: knot, width: 0.5, height: 0.24),
        _fill(const Color(0x886B3F1B)));
    canvas.drawOval(Rect.fromCenter(center: knot, width: 0.24, height: 0.1),
        _fill(const Color(0xAA4A2A12)));
    canvas.restore();
    canvas.drawLine(
        r.topLeft, r.topRight, _stroke(const Color(0xCC4A2A12), 0.06));
    canvas.drawLine(
        r.topLeft + const Offset(0, 0.06),
        r.topRight + const Offset(0, 0.06),
        _stroke(const Color(0x55FFE3B8), 0.03));
  }
  // Sunlight through leaves.
  for (var i = 0; i < 13; i++) {
    final o = Offset(rng.nextDouble() * 10, rng.nextDouble() * 10) +
        Offset(math.sin(_ph() + i), math.cos(_ph() + i * 2)) * 0.28;
    final r = 0.7 + rng.nextDouble() * 1.1;
    final b = Rect.fromCenter(center: o, width: r * 2.2, height: r * 1.5);
    canvas.drawOval(
        b,
        Paint()
          ..shader = const RadialGradient(
              colors: [Color(0x80FFF2C0), Color(0x40FFF2C0), Color(0x00FFF2C0)],
              stops: [0, 0.55, 1]).createShader(b));
  }
}

/// A dark circuit board with light running along the traces.
void _circuit(Canvas canvas) {
  canvas.drawRect(
      _board,
      Paint()
        ..shader = const RadialGradient(
                colors: [Color(0xFF1C2350), Color(0xFF0B0F22)], radius: 0.8)
            .createShader(_board));
  final rng = math.Random(11);
  for (var i = 0; i < 20; i++) {
    final col =
        const [Color(0xFF5FD3F3), Color(0xFFFF5FC8), Color(0xFF8C7BFF)][i % 3];
    var o = Offset(rng.nextInt(21) / 2, rng.nextInt(21) / 2);
    final pts = [o];
    var dir = rng.nextInt(4) * 2;
    for (var s = 0; s < 5; s++) {
      final a = dir * math.pi / 4;
      final step = (1 + rng.nextInt(3)) * 0.5;
      o += Offset(math.cos(a).roundToDouble(), math.sin(a).roundToDouble()) *
          step;
      pts.add(o);
      dir += rng.nextBool() ? 1 : -1;
    }
    final p = Path()..addPolygon(pts, false);
    canvas.drawPath(p, _stroke(_a(col, 0.34), 0.05));
    for (final e in [pts.first, pts.last]) {
      canvas.drawCircle(e, 0.11, _fill(const Color(0xFF0B0F22)));
      canvas.drawCircle(e, 0.11, _stroke(_a(col, 0.6), 0.045));
    }
    // The pulse: a bright dash with a fading tail.
    final m = p.computeMetrics().first;
    final head = ((_drift + i * 0.37) % 1.0) * (m.length + 1.4);
    for (final (back, w, a) in const [
      (1.2, 0.07, 0.35),
      (0.6, 0.09, 0.6),
      (0.2, 0.12, 1.0)
    ]) {
      final q =
          m.extractPath(math.max(0, head - back), math.min(m.length, head));
      canvas.drawPath(q, _stroke(_a(col, a * 0.35), w * 3));
      canvas.drawPath(q, _stroke(_a(_light(col, 0.4), a), w));
    }
  }
}

/// Pink icing in soft swirls, with sprinkles and sugar that twinkles.
void _frosting(Canvas canvas) {
  canvas.drawRect(
      _board,
      Paint()
        ..shader = const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFC2DA), Color(0xFFFF9CC3)])
            .createShader(_board));
  for (var y = -1.0; y < 11; y += 0.95) {
    final pts = [
      for (var x = -0.2; x <= 10.3; x += 0.15)
        Offset(x, y + 0.2 * math.sin(x * 1.9 + y * 1.3))
    ];
    final p = Path()..addPolygon(pts, false);
    canvas.drawPath(
        p.shift(const Offset(0, 0.16)), _stroke(const Color(0x33C2447E), 0.3));
    canvas.drawPath(p, _stroke(const Color(0x66FFFFFF), 0.24));
  }
  final rng = math.Random(3);
  for (var i = 0; i < 130; i++) {
    final o = Offset(rng.nextDouble() * 10, rng.nextDouble() * 10);
    final a = rng.nextDouble() * math.pi;
    final d = Offset(math.cos(a), math.sin(a)) * 0.1;
    canvas.drawLine(
        o - d + const Offset(0.02, 0.04),
        o + d + const Offset(0.02, 0.04),
        _stroke(const Color(0x33803055), 0.09));
    canvas.drawLine(o - d, o + d, _stroke(_sprinkle[i % 6], 0.085));
  }
  for (var i = 0; i < 18; i++) {
    final o = Offset(rng.nextDouble() * 10, rng.nextDouble() * 10);
    final k = math.max(0.0, math.sin(_ph() + i * 1.7));
    canvas.drawPath(_star(o, 0.3 * k + 0.01, points: 4, k: 0.2),
        _fill(_a(Colors.white, k)));
  }
}

/// Clear tropical water: depth, drifting light on the bottom, fish, foam.
void _sea(Canvas canvas) {
  canvas.drawRect(
      _board,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.1, 0.15),
          radius: 0.85,
          colors: [Color(0xFF0F7FB8), Color(0xFF1FA6CF), Color(0xFF63D6DF)],
          stops: [0, 0.55, 1],
        ).createShader(_board));
  // Fish, as shadows under the surface.
  for (final (row, n, sz, dir) in const [
    (2.4, 2, 0.5, 1),
    (5.2, 2, 0.75, -1),
    (8.1, 3, 0.4, 1)
  ]) {
    for (var k = 0; k < n; k++) {
      final u = ((k + _drift) / n) % 1.0;
      final x = -1.2 + 12.4 * (dir > 0 ? u : 1 - u);
      final o = Offset(x, row + 0.35 * math.sin(u * 2 * math.pi));
      final wag = 0.35 * math.sin(_ph(5) + k);
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.scale(sz * dir, sz);
      final body = Path()
        ..moveTo(0.8, 0)
        ..quadraticBezierTo(0.1, -0.5, -0.6, 0)
        ..quadraticBezierTo(0.1, 0.5, 0.8, 0)
        ..moveTo(-0.5, 0)
        ..lineTo(-1.0, -0.3 + wag)
        ..lineTo(-0.85, wag * 0.6)
        ..lineTo(-1.0, 0.3 + wag)
        ..close();
      canvas.drawPath(body, _fill(const Color(0x66064A78)));
      canvas.restore();
    }
  }
  final net = _lightNet();
  canvas.drawPath(net, _stroke(const Color(0x2EFFFFFF), 0.18));
  canvas.drawPath(net, _stroke(const Color(0x66E8FFFF), 0.05));
  // Little wave crests.
  for (var i = 0; i < 16; i++) {
    final o = Offset((i * 3.7) % 10, (i * 2.3 + 0.5) % 10);
    final k = math.sin(_ph() + i * 1.9);
    if (k <= 0) continue;
    final d = Offset(0.18 * k, 0);
    canvas.drawPath(
        Path()
          ..moveTo(o.dx - 0.35, o.dy)
          ..quadraticBezierTo(o.dx - 0.17 + d.dx, o.dy - 0.2, o.dx, o.dy)
          ..quadraticBezierTo(
              o.dx + 0.17 + d.dx, o.dy - 0.2, o.dx + 0.35, o.dy),
        _stroke(_a(Colors.white, 0.75 * k), 0.06));
  }
}

/// Caustics: a net of light whose knots drift.
Path _lightNet() {
  const n = 9;
  Offset knot(int x, int y) {
    final s = (x * 31 + y * 17) % 13 / 13.0 * 2 * math.pi;
    return Offset((x - 0.5 + (y.isOdd ? 0.5 : 0)) * 1.3, (y - 0.5) * 1.3) +
        Offset(math.cos(_ph() + s), math.sin(_ph() + s * 1.7)) * 0.24 +
        Offset(math.cos(s * 5), math.sin(s * 3)) * 0.22;
  }

  final net = Path();
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final q = [
        knot(x, y),
        knot(x + 1, y),
        knot(x + 1, y + 1),
        knot(x, y + 1)
      ];
      for (var i = 0; i < 4; i++) {
        final a = (q[i] + q[(i + 1) % 4]) / 2;
        final b = (q[(i + 1) % 4] + q[(i + 2) % 4]) / 2;
        final c = q[(i + 1) % 4];
        if (i == 0) net.moveTo(a.dx, a.dy);
        net.quadraticBezierTo(c.dx, c.dy, b.dx, b.dy);
      }
    }
  }
  return net;
}

/// The frame round the board: [outer] is its edge, [inner] the board's.
/// Drawn for a rim of [_frameRim]; the caller scales it.
void _frame(Canvas canvas, BoardSurface surface, Rect outer, Rect inner) {
  final rr = RRect.fromRectAndRadius(outer, const Radius.circular(18));
  final rng = math.Random(8);
  switch (surface) {
    case BoardSurface.card:
    case BoardSurface.cardNight:
      canvas.drawRRect(
          rr,
          _fill(surface == BoardSurface.card
              ? const Color(0xFFFFFDF7)
              : const Color(0xFF1D1914)));
      canvas.drawRRect(rr.deflate(1), _stroke(const Color(0xFFE0B13A), 2));
      canvas.drawRRect(rr.deflate(7), _stroke(const Color(0x99E0B13A), 1.2));
      for (final c in [
        outer.topLeft + const Offset(10, 10),
        outer.topRight + const Offset(-10, 10),
        outer.bottomLeft + const Offset(10, -10),
        outer.bottomRight + const Offset(-10, -10)
      ]) {
        canvas.drawPath(_star(c, 6), _fill(const Color(0xFFE0B13A)));
      }
    case BoardSurface.planks:
      canvas.drawRRect(
          rr,
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF8A5528), Color(0xFF5B3416)])
                .createShader(outer));
      for (var i = 2.0; i < _frameRim - 2; i += 2.6) {
        canvas.drawRRect(rr.deflate(i), _stroke(const Color(0x40311A08), 0.8));
      }
      canvas.drawRRect(rr.deflate(1), _stroke(const Color(0x88D9A868), 1.4));
      canvas.drawRect(inner.inflate(1.5), _stroke(const Color(0xCC2E1707), 3));
      for (final c in [
        outer.topLeft + const Offset(9, 9),
        outer.topRight + const Offset(-9, 9),
        outer.bottomLeft + const Offset(9, -9),
        outer.bottomRight + const Offset(-9, -9)
      ]) {
        canvas.drawCircle(c, 4.2, _fill(const Color(0xFFD9A441)));
        canvas.drawCircle(c, 4.2, _stroke(const Color(0xFF6B4A12), 1));
        canvas.drawLine(c - const Offset(2.4, 1.4), c + const Offset(2.4, 1.4),
            _stroke(const Color(0xFF6B4A12), 1.2));
      }
    case BoardSurface.circuit:
      canvas.drawRRect(rr, _fill(const Color(0xFF0D1126)));
      final breathe = 0.8 + 0.2 * math.sin(_ph(2));
      for (final (d, c) in const [
        (4.0, Color(0xFFFF5FC8)),
        (10.0, Color(0xFF5FD3F3))
      ]) {
        for (final (w, a) in const [(9.0, 0.10), (5.5, 0.2), (2.4, 1.0)]) {
          canvas.drawRRect(rr.deflate(d), _stroke(_a(c, a * breathe), w));
        }
        canvas.drawRRect(
            rr.deflate(d), _stroke(_a(Colors.white, 0.85 * breathe), 0.9));
      }
    case BoardSurface.icing:
      canvas.drawRRect(rr, _fill(Colors.white));
      canvas.save();
      canvas.clipRRect(rr);
      for (var x = -outer.height; x < outer.width; x += 22) {
        canvas.drawPath(
            Path()
              ..addPolygon([
                outer.topLeft + Offset(x, outer.height),
                outer.topLeft + Offset(x + 11, outer.height),
                outer.topLeft + Offset(x + 11 + outer.height, 0),
                outer.topLeft + Offset(x + outer.height, 0),
              ], true),
            _fill(const Color(0xFFF0577F)));
      }
      canvas.restore();
      canvas.drawRRect(rr.deflate(4), _stroke(const Color(0x88FFFFFF), 3));
      canvas.drawRRect(rr, _stroke(const Color(0xFFC23B62), 1.6));
      canvas.drawRect(inner.inflate(1), _stroke(const Color(0xFFC23B62), 2));
    case BoardSurface.sea:
      canvas.drawRRect(
          rr,
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFBE9BE), Color(0xFFE9C98B)])
                .createShader(outer));
      canvas.save();
      canvas.clipRRect(rr);
      for (var i = 0; i < 900; i++) {
        final o = outer.topLeft +
            Offset(rng.nextDouble() * outer.width,
                rng.nextDouble() * outer.height);
        canvas.drawCircle(
            o,
            0.7,
            _fill(
                i.isEven ? const Color(0x66B98A4A) : const Color(0x99FFFFFF)));
      }
      // Foam sliding up the beach and back.
      final reach = 4 + 2.5 * math.sin(_ph());
      for (final (grow, a) in [(reach + 2, 0.35), (reach, 0.9)]) {
        final pts = <Offset>[];
        final b = inner.inflate(grow);
        void side(Offset p, Offset q, Offset out) {
          final len = (q - p).distance;
          for (var d = 0.0; d < len; d += 5) {
            pts.add(Offset.lerp(p, q, d / len)! +
                out *
                    (1.6 * math.sin(d * 0.16 + _ph()) +
                        0.8 * math.sin(d * 0.37)));
          }
        }

        side(b.topLeft, b.topRight, const Offset(0, -1));
        side(b.topRight, b.bottomRight, const Offset(1, 0));
        side(b.bottomRight, b.bottomLeft, const Offset(0, 1));
        side(b.bottomLeft, b.topLeft, const Offset(-1, 0));
        canvas.drawPath(
            Path()..addPolygon(pts, true), _fill(_a(Colors.white, a)));
      }
      canvas.drawPath(
          _star(outer.topRight + const Offset(-9, 9), 9, turn: 0.3, k: 0.5),
          _fill(const Color(0xFFFF8A65)));
      canvas.drawPath(
          _star(outer.topRight + const Offset(-9, 9), 9, turn: 0.3, k: 0.5),
          _stroke(const Color(0xFFC4553A), 1));
      final shell = outer.bottomLeft + const Offset(10, -9);
      for (var i = 0; i < 5; i++) {
        final a = -math.pi + 0.35 + i * 0.6;
        canvas.drawLine(
            shell + const Offset(0, 4),
            shell + const Offset(0, 4) + Offset(math.cos(a), math.sin(a)) * 9,
            _stroke(
                i.isEven ? const Color(0xFFFFB7A5) : const Color(0xFFF58E7C),
                4));
      }
      canvas.restore();
  }
}
