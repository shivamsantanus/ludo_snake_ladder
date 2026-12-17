import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How the ladders on the Snakes & Ladders board look (F21), the other half of
/// a theme's snake and ladder pairs (see `SnakeStyle`).
///
/// A ladder is painted in its own frame, in cells: the foot's square centre at
/// the origin, +x toward the top, rails a little either side of y = 0 (inside
/// the 0.20 cells `BoardLayout.random` keeps clear).
@immutable
class LadderStyle {
  final void Function(Canvas canvas, double len) _paint;

  /// Whether it casts a shadow on the board (a glowing one doesn't).
  final bool _shadow;

  const LadderStyle._(this._paint, {bool shadow = true}) : _shadow = shadow;

  /// Paints the ladder standing on [foot] and reaching [top] (cells).
  void paint(Canvas canvas, Offset foot, Offset top) {
    final axis = top - foot;
    if (axis == Offset.zero) return;
    final len = axis.distance, angle = math.atan2(axis.dy, axis.dx);
    void frame(Offset at, void Function() draw) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(angle);
      draw();
      canvas.restore();
    }

    if (_shadow) {
      frame(foot + const Offset(0.035, 0.05), () {
        for (final y in const [-0.14, 0.14]) {
          canvas.drawLine(Offset(-0.08, y), Offset(len + 0.08, y),
              _stroke(const Color(0x30000000), 0.08));
        }
      });
    }
    frame(foot, () => _paint(canvas, len));
  }

  /// Classic: sawn timber with nails.
  static const LadderStyle timber = LadderStyle._(_timberLadder);

  /// Classic: red rails, cream rungs, rubber feet.
  static const LadderStyle painted = LadderStyle._(_paintedLadder);

  /// Classic: polished brass with ball ends.
  static const LadderStyle brass = LadderStyle._(_brassLadder);

  /// Wood: crooked planks nailed across.
  static const LadderStyle planks = LadderStyle._(_plankLadder);

  /// Wood: a toy ladder with dyed dowels.
  static const LadderStyle dowels = LadderStyle._(_dowelLadder);

  /// Wood: branches tied with twine.
  static const LadderStyle branches = LadderStyle._(_branchLadder);

  /// Neon: cyan rails, pink rungs.
  static const LadderStyle neonTubes =
      LadderStyle._(_tubeLadder, shadow: false);

  /// Neon: LED strips.
  static const LadderStyle ledStrips = LadderStyle._(_ledLadder, shadow: false);

  /// Neon: a beam of arrows pointing up.
  static const LadderStyle liftBeam = LadderStyle._(_liftLadder, shadow: false);

  /// Candy: candy-cane rails, mint rungs.
  static const LadderStyle candyCane = LadderStyle._(_caneLadder);

  /// Candy: chocolate rails, wafer rungs.
  static const LadderStyle wafer = LadderStyle._(_waferLadder);

  /// Candy: twisted liquorice, sweet rungs.
  static const LadderStyle liquorice = LadderStyle._(_liquoriceLadder);

  /// Ocean: knotted rope and planks.
  static const LadderStyle shipRope = LadderStyle._(_ropeLadder);

  /// Ocean: branching coral.
  static const LadderStyle coral = LadderStyle._(_coralLadder);

  /// Ocean: strings of pearls.
  static const LadderStyle pearls = LadderStyle._(_pearlLadder);
}

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;
Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

Iterable<double> _rungs(double len, [double every = 0.42]) sync* {
  final n = math.max(3, (len / every).round());
  for (var i = 0; i < n; i++) {
    yield len * (i + 0.5) / n;
  }
}

RRect _bar(double x0, double x1, double y0, double y1, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTRB(x0, y0, x1, y1), Radius.circular(r));

/// A solid bar with a lit edge, a shaded edge and an outline. [across]: a
/// rung, lit along its length.
void _solidBar(Canvas canvas, RRect b, Color c,
    {Color? edge, bool across = false}) {
  canvas.drawRRect(
      b,
      Paint()
        ..shader = LinearGradient(
          begin: across ? Alignment.centerLeft : Alignment.topCenter,
          end: across ? Alignment.centerRight : Alignment.bottomCenter,
          colors: [_light(c, 0.35), c, _deep(c, 0.22)],
          stops: const [0, 0.5, 1],
        ).createShader(b.outerRect));
  canvas.drawRRect(b, _stroke(edge ?? _deep(c, 0.45), 0.016));
}

const _burnt = Color(0xFF4A2A12);
const _cyan = Color(0xFF5FD3F3), _pink = Color(0xFFFF5FC8);
const _choc = Color(0xFF7A4630);

void _glowPath(Canvas canvas, Path p, Color c, double w, {double core = 0.45}) {
  for (final (k, a) in const [(5.5, 0.07), (3.6, 0.12), (2.2, 0.22)]) {
    canvas.drawPath(p, _stroke(c.withValues(alpha: a), w * k));
  }
  canvas.drawPath(p, _stroke(c, w));
  canvas.drawPath(p, _stroke(_light(c, 0.75), w * core));
}

Path _seg(double x0, double y0, double x1, double y1) => Path()
  ..moveTo(x0, y0)
  ..lineTo(x1, y1);

void _timberLadder(Canvas canvas, double len) {
  const g = 0.14, wood = Color(0xFFBC7E46);
  for (final x in _rungs(len)) {
    _solidBar(
        canvas, _bar(x - 0.035, x + 0.035, -g, g, 0.02), _light(wood, 0.3),
        across: true, edge: _deep(wood, 0.5));
  }
  for (final y in const [-g, g]) {
    _solidBar(
        canvas, _bar(-0.12, len + 0.12, y - 0.042, y + 0.042, 0.035), wood);
    for (final x in _rungs(len)) {
      canvas.drawCircle(Offset(x, y), 0.016, _fill(_deep(wood, 0.55)));
    }
  }
}

void _paintedLadder(Canvas canvas, double len) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.032, x + 0.032, -g, g, 0.015),
        const Color(0xFFFFF3D6),
        across: true, edge: const Color(0xFF8C6A3A));
  }
  for (final y in const [-g, g]) {
    _solidBar(canvas, _bar(-0.12, len + 0.12, y - 0.04, y + 0.04, 0.04),
        const Color(0xFFD8402F),
        edge: const Color(0xFF7E1C12));
    _solidBar(canvas, _bar(-0.14, -0.04, y - 0.05, y + 0.05, 0.03),
        const Color(0xFF4A4A4A));
  }
}

void _brassLadder(Canvas canvas, double len) {
  const g = 0.14, gold = Color(0xFFE6AE2C), edge = Color(0xFF8A5E00);
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.026, x + 0.026, -g, g, 0.026), gold,
        across: true, edge: edge);
  }
  for (final y in const [-g, g]) {
    _solidBar(canvas, _bar(-0.08, len + 0.08, y - 0.034, y + 0.034, 0.03), gold,
        edge: edge);
    canvas.drawLine(Offset(0, y - 0.012), Offset(len, y - 0.012),
        _stroke(const Color(0xCCFFF6CF), 0.012));
    for (final x in [-0.1, len + 0.1]) {
      canvas.drawCircle(Offset(x, y), 0.05, _fill(gold));
      canvas.drawCircle(
          Offset(x - 0.012, y - 0.015), 0.018, _fill(const Color(0xFFFFF6CF)));
      canvas.drawCircle(Offset(x, y), 0.05, _stroke(edge, 0.014));
    }
  }
}

void _plankLadder(Canvas canvas, double len) {
  const g = 0.135, oak = Color(0xFF9A6233);
  for (final y in const [-g, g]) {
    final b = _bar(-0.13, len + 0.13, y - 0.05, y + 0.05, 0.015);
    canvas.drawRRect(b, _fill(oak));
    for (final o in const [-0.02, 0.018]) {
      final pts = [
        for (var x = -0.1; x < len + 0.1; x += 0.08)
          Offset(x, y + o + 0.008 * math.sin(x * 6 + o * 80))
      ];
      canvas.drawPath(Path()..addPolygon(pts, false),
          _stroke(_burnt.withValues(alpha: 0.4), 0.01));
    }
    canvas.drawRRect(b, _stroke(_burnt, 0.022));
  }
  // Planks nailed across the front, each a touch crooked.
  for (final (n, x) in _rungs(len, 0.44).indexed) {
    canvas.save();
    canvas.translate(x, 0);
    canvas.rotate(const [0.07, -0.05, 0.03, -0.08][n % 4]);
    final b = _bar(-0.052, 0.052, -0.2, 0.2, 0.014);
    canvas.drawRRect(b, _fill(const Color(0xFFD9A868)));
    canvas.drawLine(const Offset(0.012, -0.16), const Offset(0.006, 0.15),
        _stroke(_burnt.withValues(alpha: 0.35), 0.01));
    canvas.drawRRect(b, _stroke(_burnt, 0.02));
    for (final y in const [-g, g]) {
      canvas.drawCircle(Offset(0, y), 0.017, _fill(_burnt));
    }
    canvas.restore();
  }
}

void _dowelLadder(Canvas canvas, double len) {
  const g = 0.135;
  const dye = [
    Color(0xFFC0563F),
    Color(0xFFD9A33B),
    Color(0xFF6E9A4B),
    Color(0xFF4C83A0),
  ];
  for (final (n, x) in _rungs(len).indexed) {
    _solidBar(canvas, _bar(x - 0.036, x + 0.036, -0.2, 0.2, 0.034), dye[n % 4],
        across: true, edge: _burnt);
  }
  for (final y in const [-g, g]) {
    _solidBar(canvas, _bar(-0.12, len + 0.12, y - 0.042, y + 0.042, 0.042),
        const Color(0xFFEBC68C),
        edge: _burnt);
  }
}

void _branchLadder(Canvas canvas, double len) {
  const g = 0.135, bark = Color(0xFF7A4E2A);
  for (final x in _rungs(len, 0.46)) {
    final a = Offset(x - 0.015, -0.2), b = Offset(x + 0.02, 0.2);
    canvas.drawLine(a, b, _stroke(_burnt, 0.078));
    canvas.drawLine(a, b, _stroke(const Color(0xFFA8753F), 0.05));
  }
  for (final (r, y) in const [(0, -g), (1, g)]) {
    final p = Path()
      ..addPolygon([
        for (var x = -0.12; x <= len + 0.12; x += 0.06)
          Offset(x, y + 0.014 * math.sin(x * 4.2 + r * 2))
      ], false);
    canvas.drawPath(p, _stroke(_burnt, 0.098));
    canvas.drawPath(p, _stroke(bark, 0.07));
    canvas.drawPath(
        p.shift(const Offset(0, -0.014)), _stroke(_light(bark, 0.28), 0.014));
    for (var x = 0.3 + r * 0.5; x < len; x += 1.1) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 0.07, height: 0.035),
          _stroke(_burnt, 0.012));
    }
    // Twine.
    for (final x in _rungs(len, 0.46)) {
      for (final o in const [-0.026, 0.0, 0.026]) {
        canvas.drawLine(
            Offset(x + o - 0.018, y - 0.055),
            Offset(x + o + 0.018, y + 0.055),
            _stroke(const Color(0xFFEAD3A0), 0.018));
      }
    }
  }
}

void _tubeLadder(Canvas canvas, double len) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _glowPath(canvas, _seg(x, -g + 0.04, x, g - 0.04), _pink, 0.03);
  }
  for (final y in const [-g, g]) {
    _glowPath(canvas, _seg(-0.08, y, len + 0.08, y), _cyan, 0.036);
  }
}

void _ledLadder(Canvas canvas, double len) {
  const g = 0.145;
  for (final x in _rungs(len)) {
    _glowPath(
        canvas, _seg(x, -g + 0.06, x, g - 0.06), const Color(0xFFFFD84D), 0.03);
  }
  for (final y in const [-g, g]) {
    canvas.drawLine(Offset(-0.06, y), Offset(len + 0.06, y),
        _stroke(_cyan.withValues(alpha: 0.16), 0.11));
    final n = (len / 0.115).round();
    for (var j = 0; j <= n; j++) {
      final o = Offset(len * j / n, y);
      canvas.drawCircle(o, 0.034, _fill(_cyan));
      canvas.drawCircle(o, 0.017, _fill(Colors.white));
    }
  }
}

void _liftLadder(Canvas canvas, double len) {
  const g = 0.16;
  canvas.drawRRect(
      _bar(-0.1, len + 0.1, -g, g, 0.06),
      Paint()
        ..shader = LinearGradient(colors: [
          _cyan.withValues(alpha: 0.06),
          _cyan.withValues(alpha: 0.34)
        ]).createShader(Rect.fromLTRB(0, -g, len, g)));
  for (final y in const [-g, g]) {
    canvas.drawLine(
        Offset(-0.06, y), Offset(len + 0.06, y), _stroke(_cyan, 0.02));
  }
  // Rungs as arrows pointing up the ladder, shifting colour toward the top.
  for (final x in _rungs(len, 0.3)) {
    final p = Path()
      ..moveTo(x - 0.05, -g + 0.045)
      ..lineTo(x + 0.06, 0)
      ..lineTo(x - 0.05, g - 0.045);
    _glowPath(canvas, p,
        _mix(const Color(0xFF3A7BFF), const Color(0xFF6BFFE0), x / len), 0.034);
  }
}

void _caneRail(Canvas canvas, double len, double y, Color c) {
  final b = _bar(-0.1, len + 0.1, y - 0.045, y + 0.045, 0.045);
  canvas.drawRRect(b, _fill(Colors.white));
  canvas.save();
  canvas.clipRRect(b);
  for (var x = -0.25; x < len + 0.2; x += 0.15) {
    canvas.drawPath(
        Path()
          ..addPolygon([
            Offset(x, y + 0.05),
            Offset(x + 0.07, y + 0.05),
            Offset(x + 0.15, y - 0.05),
            Offset(x + 0.08, y - 0.05),
          ], true),
        _fill(c));
  }
  canvas.restore();
  canvas.drawLine(Offset(-0.05, y - 0.018), Offset(len + 0.05, y - 0.018),
      _stroke(const Color(0x99FFFFFF), 0.016));
  canvas.drawRRect(b, _stroke(_deep(c, 0.22), 0.016));
}

void _caneLadder(Canvas canvas, double len) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.034, x + 0.034, -g, g, 0.034),
        const Color(0xFFA8E6CF),
        across: true, edge: const Color(0xFF5DAF8E));
  }
  _caneRail(canvas, len, -g, const Color(0xFFF0476F));
  _caneRail(canvas, len, g, const Color(0xFFF0476F));
}

void _waferLadder(Canvas canvas, double len) {
  const g = 0.14;
  for (final y in const [-g, g]) {
    _solidBar(canvas, _bar(-0.1, len + 0.1, y - 0.044, y + 0.044, 0.03), _choc,
        edge: const Color(0xFF4A2618));
  }
  for (final x in _rungs(len, 0.44)) {
    final b = _bar(x - 0.058, x + 0.058, -0.2, 0.2, 0.02);
    canvas.drawRRect(b, _fill(const Color(0xFFF1C27D)));
    final l = _stroke(const Color(0xFFC98F45), 0.012);
    for (final y in const [-0.12, -0.04, 0.04, 0.12]) {
      canvas.drawLine(Offset(x - 0.05, y), Offset(x + 0.05, y), l);
    }
    canvas.drawLine(Offset(x, -0.19), Offset(x, 0.19), l);
    canvas.drawRRect(b, _stroke(const Color(0xFFA86F2E), 0.018));
  }
}

void _liquoriceLadder(Canvas canvas, double len) {
  const g = 0.14;
  const pills = [
    Color(0xFFFFC93C),
    Color(0xFF7FD8BE),
    Color(0xFF9AB8FF),
    Color(0xFFFF9E80)
  ];
  for (final (n, x) in _rungs(len).indexed) {
    _solidBar(canvas, _bar(x - 0.042, x + 0.042, -g, g, 0.04), pills[n % 4],
        across: true, edge: _deep(pills[n % 4], 0.3));
  }
  // Twisted rails: two strands.
  for (final y in const [-g, g]) {
    for (final (ph, col) in const [
      (0.0, Color(0xFFD93F7A)),
      (math.pi, Color(0xFFFF7FAE))
    ]) {
      final p = Path()
        ..addPolygon([
          for (var x = -0.1; x <= len + 0.1; x += 0.02)
            Offset(x, y + 0.022 * math.sin(x * 24 + ph))
        ], false);
      canvas.drawPath(p, _stroke(const Color(0xFF9C2355), 0.056));
      canvas.drawPath(p, _stroke(col, 0.038));
    }
  }
}

void _ropeLadder(Canvas canvas, double len) {
  const g = 0.145, rope = Color(0xFFE2C48F), dark = Color(0xFF8A6A3C);
  for (final x in _rungs(len, 0.44)) {
    _solidBar(canvas, _bar(x - 0.045, x + 0.045, -0.195, 0.195, 0.02),
        const Color(0xFFA9774A),
        across: true, edge: const Color(0xFF5B3A1E));
  }
  for (final y in const [-g, g]) {
    final a = Offset(-0.12, y), b = Offset(len + 0.12, y);
    canvas.drawLine(a, b, _stroke(dark, 0.08));
    canvas.drawLine(a, b, _stroke(rope, 0.058));
    for (var x = -0.1; x < len + 0.1; x += 0.062) {
      canvas.drawLine(Offset(x - 0.018, y + 0.022),
          Offset(x + 0.018, y - 0.022), _stroke(dark, 0.014));
    }
    // A knot on every plank.
    for (final x in _rungs(len, 0.44)) {
      final knot =
          Rect.fromCenter(center: Offset(x, y), width: 0.1, height: 0.088);
      canvas.drawOval(knot, _fill(rope));
      canvas.drawOval(knot, _stroke(dark, 0.016));
      canvas.drawLine(Offset(x - 0.02, y + 0.022), Offset(x + 0.02, y - 0.022),
          _stroke(dark, 0.014));
    }
  }
}

void _coralLadder(Canvas canvas, double len) {
  const g = 0.125;
  final all = Path();
  for (final (r, y) in const [(0, -g), (1, g)]) {
    all.addPolygon([
      for (var x = -0.1; x <= len + 0.1; x += 0.05)
        Offset(x, y + 0.014 * math.sin(x * 5 + r * 1.7))
    ], false);
    // Little branches on the outside.
    final sd = r == 0 ? -1.0 : 1.0;
    for (var x = 0.1 + r * 0.14; x < len; x += 0.3) {
      all
        ..moveTo(x, y)
        ..lineTo(x + 0.06, y + sd * 0.062);
    }
  }
  for (final x in _rungs(len)) {
    all
      ..moveTo(x, -g)
      ..quadraticBezierTo(x + 0.03, 0, x, g);
  }
  canvas.drawPath(all, _stroke(const Color(0xFFB5402F), 0.078));
  canvas.drawPath(all, _stroke(const Color(0xFFFF7F6B), 0.05));
  canvas.drawPath(all.shift(const Offset(-0.006, -0.01)),
      _stroke(const Color(0x99FFD2C4), 0.014));
}

void _pearlLadder(Canvas canvas, double len) {
  const g = 0.145;
  for (final x in _rungs(len)) {
    _solidBar(
        canvas, _bar(x - 0.03, x + 0.03, -g, g, 0.03), const Color(0xFF4FB6C9),
        across: true, edge: const Color(0xFF1F7287));
  }
  for (final y in const [-g, g]) {
    final n = (len / 0.1).round();
    for (var j = -1; j <= n + 1; j++) {
      final b = Rect.fromCircle(center: Offset(len * j / n, y), radius: 0.052);
      canvas.drawOval(
          b,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.4, -0.5),
              radius: 1.1,
              colors: [Colors.white, Color(0xFFF3ECF4), Color(0xFFAFC3D4)],
              stops: [0, 0.45, 1],
            ).createShader(b));
      canvas.drawOval(b, _stroke(const Color(0xFF6E93A3), 0.012));
    }
  }
}
