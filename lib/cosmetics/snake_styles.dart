import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How the snakes on the Snakes & Ladders board look (F21). Each theme brings
/// three snake and ladder pairs (`BoardLook.pairs`); the player picks only the
/// theme.
///
/// A style paints one whole snake, in cells (one unit = one square), along the
/// [SnakeSpine] it is given. The spine is also the path the swallowed token's
/// lump travels, so a style must keep its body on it, and stay about inside
/// the footprint `BoardLayout.random` keeps clear (0.46 cells each side).
@immutable
class SnakeStyle {
  final void Function(Canvas canvas, SnakeSpine s, Color c, int i) _paint;
  final Color Function(Color c)? _body;

  const SnakeStyle._(this._paint, [this._body]);

  /// Paints the snake lying on [spine] in [color]; it is the [index]th on the
  /// board.
  void paint(Canvas canvas, SnakeSpine spine, Color color, int index) =>
      _paint(canvas, spine, color, index);

  /// The body's colour for a snake painted in [color]: the lump going down it
  /// is drawn in this.
  Color bodyColor(Color color) => _body?.call(color) ?? color;

  /// Classic: round spots and big friendly eyes.
  static const SnakeStyle storybook = SnakeStyle._(_storybookSnake);

  /// Classic: cream diamonds and a viper's head.
  static const SnakeStyle diamondback = SnakeStyle._(_diamondSnake);

  /// Classic: black and cream rings.
  static const SnakeStyle coralBands = SnakeStyle._(_coralSnake);

  /// Wood: chiselled from stained wood.
  static const SnakeStyle carved = SnakeStyle._(_carvedSnake, _stain);

  /// Wood: a jointed toy of painted blocks.
  static const SnakeStyle toyBlocks = SnakeStyle._(_toySnake);

  /// Wood: a twisting vine with leaves.
  static const SnakeStyle vine = SnakeStyle._(_vineSnake, _vine);

  /// Neon: a hollow neon-sign tube.
  static const SnakeStyle glassTube = SnakeStyle._(_tubeSnake);

  /// Neon: a chain of LEDs.
  static const SnakeStyle ledChain = SnakeStyle._(_ledSnake);

  /// Neon: a white-hot core in a glow.
  static const SnakeStyle plasma = SnakeStyle._(_plasmaSnake);

  /// Candy: candy stripes.
  static const SnakeStyle striped = SnakeStyle._(_stripeSnake);

  /// Candy: a two-flavour gummy worm, sugared.
  static const SnakeStyle gummy = SnakeStyle._(_gummySnake);

  /// Candy: gumballs on a string.
  static const SnakeStyle gumballs = SnakeStyle._(_gumballSnake);

  /// Ocean: a banded eel with rippling fins.
  static const SnakeStyle reefEel = SnakeStyle._(_eelSnake);

  /// Ocean: a scaled serpent with gold plates.
  static const SnakeStyle seaSerpent = SnakeStyle._(_serpentSnake);

  /// Ocean: an octopus and its long arm.
  static const SnakeStyle tentacle = SnakeStyle._(_tentacleSnake);
}

/// A snake's centreline from [head] to [tail] (cells): a wave that eases in at
/// the head and out at the tail.
class SnakeSpine {
  final Offset head, tail;
  late final double len;
  late final Offset _dir, _perp;
  late final int _waves;
  late final List<double> _arc; // arc length at i / _n
  static const _n = 120;

  /// Widest half-width, in cells.
  final double half;

  SnakeSpine(this.head, this.tail, {this.half = 0.15}) {
    final axis = tail - head;
    len = axis.distance;
    _dir = axis / len;
    _perp = Offset(-_dir.dy, _dir.dx);
    _waves = math.max(1, (len / 1.7).round());
    _arc = [0];
    for (var i = 1; i <= _n; i++) {
      _arc.add(_arc.last + (at(i / _n) - at((i - 1) / _n)).distance);
    }
  }

  SnakeSpine withHalf(double h) => SnakeSpine(head, tail, half: h);

  double get total => _arc.last;

  Offset at(double t) {
    final lateral = 0.30 *
        math.sin(t * _waves * 2 * math.pi) *
        (0.35 + 0.65 * math.sin(math.pi * t));
    return head + _dir * (len * t) + _perp * lateral;
  }

  Offset tangent(double t) {
    final d = at(math.min(1, t + 0.004)) - at(math.max(0, t - 0.004));
    return d / d.distance;
  }

  Offset normal(double t) {
    final g = tangent(t);
    return Offset(-g.dy, g.dx);
  }

  /// Half-width: a slim neck, a full body, a fine tail.
  double hw(double t) {
    if (t < 0.15) return half * (0.78 + 0.22 * t / 0.15);
    final u = (t - 0.15) / 0.85;
    return half * (1 - math.pow(u, 1.9).toDouble()) + 0.010;
  }

  /// The curve parameter [d] cells along the body.
  double tOf(double d) {
    if (d <= 0) return 0;
    for (var i = 1; i <= _n; i++) {
      if (_arc[i] >= d) {
        return (i - 1 + (d - _arc[i - 1]) / (_arc[i] - _arc[i - 1])) / _n;
      }
    }
    return 1;
  }

  /// The body (or a length of it), [k] times as wide, moved by [shift]
  /// half-widths.
  Path ribbon(
      {double from = 0,
      double to = 1,
      double k = 1,
      Offset shift = Offset.zero}) {
    final steps = math.max(2, ((to - from) * _n).ceil());
    final l = <Offset>[], r = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final t = from + (to - from) * i / steps;
      final w = hw(t);
      final o = at(t) + shift * w;
      l.add(o + normal(t) * (w * k));
      r.add(o - normal(t) * (w * k));
    }
    return Path()..addPolygon([...l, ...r.reversed], true);
  }

  /// The centreline from [from] to [to].
  Path line({double from = 0, double to = 1}) {
    final steps = math.max(2, ((to - from) * _n).ceil());
    return Path()
      ..addPolygon(
          [for (var i = 0; i <= steps; i++) at(from + (to - from) * i / steps)],
          false);
  }

  /// A slanted stripe across the body, [d]..[d]+[w] cells along it.
  Path slant(double d, double w, double skew) {
    final a = tOf(d), b = tOf(d + w), c = tOf(d + skew), e = tOf(d + skew + w);
    return Path()
      ..addPolygon([
        at(a) + normal(a) * hw(a) * 1.1,
        at(b) + normal(b) * hw(b) * 1.1,
        at(e) - normal(e) * hw(e) * 1.1,
        at(c) - normal(c) * hw(c) * 1.1,
      ], true);
  }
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

const _sun = Offset(-0.55, -0.83);

void _snakeShadow(Canvas canvas, SnakeSpine s, [double alpha = 0.2]) {
  final p = Path.combine(PathOperation.union, s.ribbon(),
      Path()..addOval(Rect.fromCircle(center: s.head, radius: 0.2)));
  canvas.drawPath(p.shift(const Offset(0.035, 0.055)),
      _fill(Colors.black.withValues(alpha: alpha)));
}

/// Rounds a filled body: a shaded lower side and a soft shine along the top.
void _round(Canvas canvas, SnakeSpine s,
    {double shade = 0.2, double shine = 0.4}) {
  canvas.drawPath(
    Path.combine(
        PathOperation.difference, s.ribbon(), s.ribbon(shift: _sun * 0.5)),
    _fill(Colors.black.withValues(alpha: shade)),
  );
  canvas.drawPath(s.ribbon(from: 0.06, to: 0.85, k: 0.16, shift: _sun * 0.48),
      _fill(Colors.white.withValues(alpha: shine)));
}

/// Draws in the head's own frame: origin on the head's square, +x the way it
/// faces, one unit = one cell.
void _atHead(Canvas canvas, SnakeSpine s, void Function() draw) {
  final g = -s.tangent(0.01);
  canvas.save();
  canvas.translate(s.head.dx, s.head.dy);
  canvas.rotate(math.atan2(g.dy, g.dx));
  draw();
  canvas.restore();
}

/// Draws in a body frame at [t]: +x toward the tail.
void _atBody(
    Canvas canvas, SnakeSpine s, double t, void Function(double hw) draw) {
  final o = s.at(t), g = s.tangent(t);
  canvas.save();
  canvas.translate(o.dx, o.dy);
  canvas.rotate(math.atan2(g.dy, g.dx));
  draw(s.hw(t));
  canvas.restore();
}

/// A soft, rounded snout.
Path _egg(double b, double f, double h) => Path()
  ..moveTo(-b, 0)
  ..cubicTo(-b, -h * 1.25, f * 0.35, -h * 1.2, f * 0.8, -h * 0.55)
  ..cubicTo(f * 1.06, -h * 0.3, f * 1.06, h * 0.3, f * 0.8, h * 0.55)
  ..cubicTo(f * 0.35, h * 1.2, -b, h * 1.25, -b, 0)
  ..close();

/// A viper's wedge: wide jaws, narrow nose.
Path _wedge(double b, double f, double h) => Path()
  ..moveTo(-b, -h * 0.35)
  ..cubicTo(-b * 0.9, -h * 1.1, -b * 0.2, -h * 1.15, f * 0.25, -h * 0.8)
  ..lineTo(f * 0.85, -h * 0.42)
  ..quadraticBezierTo(f * 1.1, 0, f * 0.85, h * 0.42)
  ..lineTo(f * 0.25, h * 0.8)
  ..cubicTo(-b * 0.2, h * 1.15, -b * 0.9, h * 1.1, -b, h * 0.35)
  ..close();

void _tongue(Canvas canvas, double f, Color c, {double w = 0.03}) {
  final p = Path()
    ..moveTo(f, 0)
    ..lineTo(f + 0.09, 0)
    ..lineTo(f + 0.15, -0.05)
    ..moveTo(f + 0.09, 0)
    ..lineTo(f + 0.15, 0.05);
  canvas.drawPath(p, _stroke(c, w));
}

void _eyes(Canvas canvas, double x, double y, double r,
    {Color white = Colors.white,
    Color pupil = const Color(0xFF1B1B1B),
    bool slit = false}) {
  for (final s in const [-1.0, 1.0]) {
    final o = Offset(x, y * s);
    canvas.drawCircle(o, r, _fill(white));
    if (slit) {
      canvas.drawOval(
          Rect.fromCenter(
              center: o + Offset(r * 0.1, 0), width: r * 1.5, height: r * 0.6),
          _fill(pupil));
    } else {
      canvas.drawCircle(o + Offset(r * 0.22, 0), r * 0.58, _fill(pupil));
      canvas.drawCircle(
          o + Offset(r * 0.05, -r * 0.25), r * 0.2, _fill(Colors.white));
    }
  }
}

const _red = Color(0xFFE53935);
const _burnt = Color(0xFF4A2A12);
const _pink = Color(0xFFFF5FC8);
const _night = Color(0xFF0A0E1D);
const _plum = Color(0xFF4A2A40);
Color _stain(Color c) => _mix(c, const Color(0xFF9A6233), 0.45);
Color _vine(Color c) => _mix(const Color(0xFF6F8F35), c, 0.35);

void _glowPath(Canvas canvas, Path p, Color c, double w, {double core = 0.45}) {
  for (final (k, a) in const [(5.5, 0.07), (3.6, 0.12), (2.2, 0.22)]) {
    canvas.drawPath(p, _stroke(c.withValues(alpha: a), w * k));
  }
  canvas.drawPath(p, _stroke(c, w));
  canvas.drawPath(p, _stroke(_light(c, 0.75), w * core));
}

void _storybookSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s);
  final edge = _deep(c, 0.42);
  canvas.drawPath(s.ribbon(), _fill(c));
  // Round spots down the back, shrinking with the body.
  for (var d = 0.32; d < s.total * 0.86; d += 0.26) {
    final t = s.tOf(d);
    canvas.drawCircle(s.at(t), s.hw(t) * 0.52, _fill(_light(c, 0.62)));
    canvas.drawCircle(s.at(t), s.hw(t) * 0.26, _fill(_deep(c, 0.12)));
  }
  _round(canvas, s);
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.026));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.24, _red);
    final h = _egg(0.17, 0.26, 0.19);
    canvas.drawPath(h, _fill(_light(c, 0.12)));
    canvas.drawPath(h, _stroke(edge, 0.026));
    _eyes(canvas, 0.05, 0.1, 0.075);
    for (final y in const [-0.045, 0.045]) {
      canvas.drawCircle(Offset(0.2, y), 0.013, _fill(edge));
    }
  });
}

void _diamondSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s);
  final edge = _deep(c, 0.5);
  canvas.drawPath(s.ribbon(), _fill(_light(c, 0.1)));
  for (var d = 0.3; d < s.total * 0.9; d += 0.25) {
    _atBody(canvas, s, s.tOf(d), (w) {
      final p = Path()
        ..addPolygon([
          const Offset(-0.12, 0),
          Offset(0, -w * 0.86),
          const Offset(0.12, 0),
          Offset(0, w * 0.86),
        ], true);
      canvas.drawPath(p, _fill(_deep(c, 0.45)));
      canvas.save();
      canvas.scale(0.55);
      canvas.drawPath(p, _fill(const Color(0xFFFFE9A8)));
      canvas.restore();
    });
  }
  _round(canvas, s, shine: 0.28);
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.026));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.25, _red);
    final h = _wedge(0.18, 0.26, 0.2);
    canvas.drawPath(h, _fill(_light(c, 0.1)));
    canvas.drawPath(
        Path()
          ..moveTo(-0.14, 0)
          ..lineTo(0.0, -0.07)
          ..lineTo(0.12, 0)
          ..lineTo(0.0, 0.07)
          ..close(),
        _fill(_deep(c, 0.4)));
    canvas.drawPath(h, _stroke(edge, 0.026));
    _eyes(canvas, 0.06, 0.115, 0.052,
        white: const Color(0xFFFFD54F), slit: true);
  });
}

void _coralSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s);
  const ink = Color(0xFF2A2730), cream = Color(0xFFFFF6DC);
  canvas.drawPath(s.ribbon(), _fill(c));
  for (var d = 0.34; d < s.total * 0.97; d += 0.36) {
    void band(double a, double w, Color col) => canvas.drawPath(
        s.ribbon(from: s.tOf(d + a), to: s.tOf(d + a + w)), _fill(col));
    band(0, 0.05, cream);
    band(0.05, 0.075, ink);
    band(0.125, 0.05, cream);
  }
  _round(canvas, s, shine: 0.45);
  canvas.drawPath(s.ribbon(), _stroke(_deep(c, 0.5), 0.024));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.23, _red);
    final h = _egg(0.17, 0.25, 0.175);
    canvas.drawPath(h, _fill(c));
    canvas.save();
    canvas.clipPath(h);
    canvas.drawRect(const Rect.fromLTRB(0.13, -0.3, 0.4, 0.3), _fill(ink));
    canvas.drawRect(const Rect.fromLTRB(0.09, -0.3, 0.13, 0.3), _fill(cream));
    canvas.restore();
    canvas.drawPath(h, _stroke(_deep(c, 0.5), 0.024));
    _eyes(canvas, 0.02, 0.1, 0.06);
  });
}

void _carvedSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s, 0.26);
  final w = _stain(c);
  canvas.drawPath(s.ribbon(), _fill(w));
  // Grain running the length of the body.
  for (final (off, a) in const [
    (-0.55, 0.22),
    (-0.2, 0.14),
    (0.15, 0.2),
    (0.5, 0.16)
  ]) {
    final pts = [
      for (var j = 0; j <= 90; j++)
        s.at(j / 100) +
            s.normal(j / 100) *
                s.hw(j / 100) *
                (off + 0.13 * math.sin(j * 0.21 + off * 9))
    ];
    canvas.drawPath(Path()..addPolygon(pts, false),
        _stroke(_burnt.withValues(alpha: a + 0.12), 0.011));
  }
  // Chisel cuts: open Vs.
  for (var d = 0.34; d < s.total * 0.88; d += 0.19) {
    _atBody(canvas, s, s.tOf(d), (h) {
      final v = Path()
        ..moveTo(-h * 0.35, -h * 0.75)
        ..lineTo(h * 0.35, 0)
        ..lineTo(-h * 0.35, h * 0.75);
      canvas.drawPath(v.shift(const Offset(0.013, 0.013)),
          _stroke(_light(w, 0.45).withValues(alpha: 0.8), 0.016));
      canvas.drawPath(v, _stroke(_burnt, 0.02));
    });
  }
  _round(canvas, s, shade: 0.22, shine: 0.16);
  canvas.drawPath(s.ribbon(), _stroke(_burnt, 0.032));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.24, const Color(0xFF9C2F1C), w: 0.036);
    final h = _wedge(0.18, 0.26, 0.195);
    canvas.drawPath(h, _fill(_light(w, 0.08)));
    canvas.drawPath(
        Path()
          ..moveTo(-0.1, -0.06)
          ..quadraticBezierTo(0.05, -0.03, 0.19, -0.035)
          ..moveTo(-0.1, 0.06)
          ..quadraticBezierTo(0.05, 0.03, 0.19, 0.035),
        _stroke(_burnt.withValues(alpha: 0.55), 0.012));
    canvas.drawPath(h, _stroke(_burnt, 0.032));
    for (final y in const [-0.11, 0.11]) {
      canvas.drawCircle(Offset(0.05, y), 0.048, _fill(_burnt));
      canvas.drawCircle(Offset(0.05, y), 0.028, _fill(const Color(0xFFF6DFA8)));
    }
  });
}

RRect _bar(double x0, double x1, double y0, double y1, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTRB(x0, y0, x1, y1), Radius.circular(r));

void _toySnake(Canvas canvas, SnakeSpine s0, Color c, int i) {
  final s = s0.withHalf(0.155);
  _snakeShadow(canvas, s, 0.18);
  canvas.drawPath(s.line(to: 0.96), _stroke(_burnt, 0.03));
  const maple = Color(0xFFEBC68C);
  final dye = _mix(c, const Color(0xFF9A6233), 0.18);
  final blocks = <(double, double)>[];
  for (var d = 0.27; d < s.total - 0.1;) {
    final w = 0.1 + s.hw(s.tOf(d)) * 0.55;
    blocks.add((d, w));
    d += w + 0.022;
  }
  for (final (j, (d, w)) in blocks.indexed.toList().reversed) {
    _atBody(canvas, s, s.tOf(d), (hw) {
      final h = math.max(hw, 0.035);
      final r = math.min(0.05, h * 0.6);
      final b = _bar(-w / 2, w / 2, -h, h, r);
      canvas.drawRRect(b, _fill(j.isEven ? maple : dye));
      canvas.drawRRect(
          _bar(-w / 2, w / 2, h * 0.35, h, r), _fill(const Color(0x22000000)));
      canvas.drawRRect(_bar(-w * 0.3, w * 0.3, -h * 0.75, -h * 0.5, 0.01),
          _fill(Colors.white.withValues(alpha: 0.4)));
      canvas.drawRRect(b, _stroke(_burnt, 0.02));
    });
  }
  _atHead(canvas, s, () {
    _tongue(canvas, 0.24, const Color(0xFFC0392B), w: 0.036);
    final h = _bar(-0.17, 0.25, -0.18, 0.18, 0.13);
    canvas.drawRRect(h, _fill(dye));
    canvas.save();
    canvas.clipRRect(h);
    canvas.drawRect(const Rect.fromLTRB(-0.2, -0.2, -0.1, 0.2), _fill(maple));
    canvas.restore();
    canvas.drawRRect(h, _stroke(_burnt, 0.024));
    _eyes(canvas, 0.07, 0.085, 0.062);
  });
}

void _vineSnake(Canvas canvas, SnakeSpine s0, Color c, int i) {
  final s = s0.withHalf(0.125);
  _snakeShadow(canvas, s, 0.22);
  final vine = _vine(c);
  final edge = _deep(vine, 0.55);
  // Leaves, left and right in turn, under the stem.
  var side = 1.0;
  for (var d = 0.42; d < s.total * 0.93; d += 0.3) {
    _atBody(canvas, s, s.tOf(d), (h) {
      canvas.translate(0, side * h * 0.8);
      canvas.rotate(side * 0.75);
      final z = 0.13 + h * 0.5;
      final leaf = Path()
        ..quadraticBezierTo(z * 0.5, -z * 0.5, z, 0)
        ..quadraticBezierTo(z * 0.5, z * 0.5, 0, 0);
      final col = _mix(const Color(0xFF7FB03C), c, side > 0 ? 0.12 : 0.28);
      canvas.drawPath(leaf, _fill(col));
      canvas.drawLine(
          Offset.zero, Offset(z * 0.75, 0), _stroke(_deep(col, 0.35), 0.01));
      canvas.drawPath(leaf, _stroke(edge, 0.018));
    });
    side = -side;
  }
  canvas.drawPath(s.ribbon(), _fill(vine));
  // Bark twisting round the stem.
  canvas.save();
  canvas.clipPath(s.ribbon());
  for (var d = 0.2; d < s.total; d += 0.17) {
    canvas.drawPath(s.slant(d, 0.045, 0.1), _fill(_deep(vine, 0.22)));
  }
  canvas.restore();
  _round(canvas, s, shine: 0.25);
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.026));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.24, const Color(0xFFC0392B));
    final h = _wedge(0.18, 0.26, 0.18);
    canvas.drawPath(h, _fill(vine));
    canvas.drawLine(const Offset(-0.15, 0), const Offset(0.16, 0),
        _stroke(_deep(vine, 0.3), 0.014));
    canvas.drawPath(h, _stroke(edge, 0.026));
    _eyes(canvas, 0.05, 0.1, 0.055, white: const Color(0xFFFFE082), slit: true);
  });
}

void _tubeSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  final g = -s.tangent(0.01);
  final m = Matrix4.identity()
    ..translateByDouble(s.head.dx, s.head.dy, 0, 1)
    ..rotateZ(math.atan2(g.dy, g.dx));
  final head = _egg(0.16, 0.25, 0.18).transform(m.storage);
  final whole = Path.combine(PathOperation.union, s.ribbon(), head);
  canvas.drawPath(whole, _fill(_mix(_night, c, 0.16)));
  _glowPath(canvas, whole, c, 0.034);
  // A dashed inner filament.
  for (var d = 0.34; d < s.total * 0.8; d += 0.2) {
    canvas.drawPath(s.line(from: s.tOf(d), to: s.tOf(d + 0.1)),
        _stroke(c.withValues(alpha: 0.85), 0.024));
  }
  _atHead(canvas, s, () {
    _tongue(canvas, 0.28, _pink, w: 0.028);
    for (final y in const [-0.085, 0.085]) {
      canvas.drawCircle(Offset(0.06, y), 0.07, _fill(c.withValues(alpha: 0.3)));
      canvas.drawCircle(Offset(0.06, y), 0.04, _fill(Colors.white));
    }
  });
}

void _ledSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  canvas.drawPath(s.line(to: 0.98), _stroke(c.withValues(alpha: 0.10), 0.34));
  canvas.drawPath(s.line(to: 0.98), _stroke(_night, 0.05));
  for (var d = 0.28; d < s.total - 0.02;) {
    final t = s.tOf(d), o = s.at(t);
    final r = math.max(0.022, s.hw(t) * 0.74);
    canvas.drawCircle(o, r * 1.5, _fill(c.withValues(alpha: 0.16)));
    canvas.drawCircle(o, r, _fill(c));
    canvas.drawCircle(o, r * 0.5, _fill(_light(c, 0.8)));
    d += r * 2 + 0.028;
  }
  _atHead(canvas, s, () {
    _tongue(canvas, 0.23, _pink, w: 0.028);
    final h = _wedge(0.16, 0.24, 0.19);
    for (final (w, a) in const [(0.2, 0.08), (0.12, 0.14)]) {
      canvas.drawPath(h, _stroke(c.withValues(alpha: a), w));
    }
    canvas.drawPath(h, _fill(c));
    canvas.drawPath(_wedge(0.1, 0.17, 0.12), _fill(_mix(_night, c, 0.2)));
    for (final y in const [-0.055, 0.055]) {
      canvas.drawCircle(Offset(0.04, y), 0.03, _fill(Colors.white));
    }
  });
}

void _plasmaSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  for (final (w, a) in const [(1.9, 0.10), (1.5, 0.16), (1.2, 0.3)]) {
    canvas.drawPath(s.ribbon(k: w), _fill(c.withValues(alpha: a)));
  }
  canvas.drawPath(s.ribbon(), _fill(c));
  canvas.drawPath(s.ribbon(k: 0.62), _fill(_light(c, 0.45)));
  canvas.drawPath(s.ribbon(k: 0.28), _fill(Colors.white));
  // Sparks either side.
  var side = 1.0;
  for (var d = 0.5; d < s.total * 0.85; d += 0.42) {
    final t = s.tOf(d);
    canvas.drawCircle(s.at(t) + s.normal(t) * side * (s.hw(t) + 0.07), 0.016,
        _fill(_light(c, 0.6)));
    side = -side;
  }
  _atHead(canvas, s, () {
    _tongue(canvas, 0.25, Colors.white, w: 0.026);
    final h = _wedge(0.17, 0.26, 0.2);
    for (final (w, a) in const [(0.2, 0.10), (0.11, 0.2)]) {
      canvas.drawPath(h, _stroke(c.withValues(alpha: a), w));
    }
    canvas.drawPath(h, _fill(c));
    canvas.drawPath(h, _stroke(_light(c, 0.6), 0.02));
    for (final sd in const [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(0.0, 0.13 * sd)
            ..lineTo(0.13, 0.05 * sd)
            ..lineTo(0.02, 0.045 * sd)
            ..close(),
          _fill(_night));
    }
  });
}

void _stripeSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s, 0.14);
  canvas.drawPath(s.ribbon(), _fill(Colors.white));
  canvas.save();
  canvas.clipPath(s.ribbon());
  for (var d = 0.0; d < s.total; d += 0.2) {
    canvas.drawPath(s.slant(d, 0.1, 0.13), _fill(c));
  }
  canvas.restore();
  _round(canvas, s, shade: 0.1, shine: 0.75);
  canvas.drawPath(s.ribbon(), _stroke(_deep(c, 0.18), 0.024));
  _atHead(canvas, s, () {
    _tongue(canvas, 0.24, const Color(0xFFFF5C8A));
    final h = _egg(0.18, 0.25, 0.195);
    canvas.drawPath(h, _fill(c));
    canvas.drawOval(const Rect.fromLTRB(-0.12, -0.16, 0.04, -0.1),
        _fill(Colors.white.withValues(alpha: 0.6)));
    canvas.drawPath(h, _stroke(_deep(c, 0.18), 0.024));
    _eyes(canvas, 0.06, 0.09, 0.068, pupil: _plum);
    for (final y in const [-0.145, 0.145]) {
      canvas.drawCircle(
          Offset(-0.05, y), 0.032, _fill(const Color(0x99FF8FB5)));
    }
  });
}

void _gummySnake(Canvas canvas, SnakeSpine s0, Color c, int i) {
  final s = s0.withHalf(0.16);
  _snakeShadow(canvas, s, 0.12);
  // Second flavours chosen per colour, so the blend never goes muddy.
  final b = const [
    Color(0xFFFFE066),
    Color(0xFF9CC4FF),
    Color(0xFFFF8FC0),
    Color(0xFFFFD54F),
    Color(0xFF7FE0E0),
    Color(0xFFFFB366),
  ][i % 6];
  // Two flavours melting into each other, in soft ridges.
  final segs = <(double, double)>[];
  for (var d = 0.1; d < s.total - 0.02; d += 0.125) {
    segs.add((d, math.max(0.03, s.hw(s.tOf(d)))));
  }
  for (final (d, r) in segs.reversed) {
    final t = s.tOf(d);
    final col = _mix(c, b, ((t - 0.25) / 0.5).clamp(0.0, 1.0));
    canvas.drawCircle(s.at(t), r, _fill(_light(col, 0.12)));
    canvas.drawCircle(
        s.at(t), r, _stroke(_deep(col, 0.15).withValues(alpha: 0.7), 0.014));
  }
  for (final (d, r) in segs) {
    final t = s.tOf(d);
    canvas.drawOval(
        Rect.fromCenter(
            center: s.at(t) + _sun * r * 0.5, width: r * 0.55, height: r * 0.4),
        _fill(Colors.white.withValues(alpha: 0.55)));
  }
  // Sugar.
  final rng = math.Random(i + 4);
  for (var n = 0; n < s.total * 26; n++) {
    final t = rng.nextDouble() * 0.92;
    final o = s.at(t) + s.normal(t) * s.hw(t) * (rng.nextDouble() * 1.8 - 0.9);
    canvas.drawRect(Rect.fromCenter(center: o, width: 0.016, height: 0.016),
        _fill(Colors.white.withValues(alpha: 0.9)));
  }
  _atHead(canvas, s, () {
    final h = _egg(0.17, 0.24, 0.195);
    canvas.drawPath(h, _fill(_light(c, 0.1)));
    canvas.drawPath(h, _stroke(_deep(c, 0.18), 0.02));
    canvas.drawOval(const Rect.fromLTRB(-0.12, -0.15, 0.02, -0.09),
        _fill(Colors.white.withValues(alpha: 0.6)));
    _eyes(canvas, 0.07, 0.085, 0.062, pupil: _plum);
    canvas.drawArc(const Rect.fromLTRB(0.12, -0.06, 0.2, 0.06), -1.2, 2.4,
        false, _stroke(_deep(c, 0.4), 0.018));
  });
}

void _gumballSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  _snakeShadow(canvas, s, 0.1);
  canvas.drawPath(s.line(to: 0.99), _stroke(const Color(0xFFD59AB8), 0.024));
  final balls = <(double, double)>[];
  for (var d = 0.27; d < s.total - 0.03;) {
    final r = math.max(0.028, s.hw(s.tOf(d)) * 0.97);
    balls.add((d, r));
    d += r * 1.86;
  }
  for (final (j, (d, r)) in balls.indexed.toList().reversed) {
    final o = s.at(s.tOf(d));
    // The snake's own colour every other ball, so it still reads as one snake.
    final col = j.isOdd
        ? c
        : const [
            Color(0xFFFFE08A),
            Colors.white,
            Color(0xFFBDEBFF)
          ][(j ~/ 2) % 3];
    canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            radius: 1.1,
            colors: [_light(col, 0.5), col, _deep(col, 0.14)],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: o, radius: r)));
    canvas.drawCircle(o, r, _stroke(_deep(_mix(col, c, 0.3), 0.2), 0.014));
    canvas.drawCircle(o + _sun * r * 0.5, r * 0.2, _fill(Colors.white));
  }
  _atHead(canvas, s, () {
    _tongue(canvas, 0.22, const Color(0xFFFF5C8A));
    const o = Offset(0.03, 0);
    canvas.drawCircle(o, 0.2, _fill(_light(c, 0.1)));
    canvas.drawCircle(o, 0.2, _stroke(_deep(c, 0.22), 0.02));
    canvas.drawOval(const Rect.fromLTRB(-0.1, -0.16, 0.03, -0.1),
        _fill(Colors.white.withValues(alpha: 0.7)));
    _eyes(canvas, 0.08, 0.085, 0.065, pupil: _plum);
  });
}

void _eelSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  final edge = _deep(c, 0.5);
  _snakeShadow(canvas, s, 0.16);
  // One rippling fin down each side.
  for (final sd in const [-1.0, 1.0]) {
    final out = <Offset>[], inn = <Offset>[];
    for (var j = 0; j <= 140; j++) {
      final t = 0.1 + 0.9 * j / 140;
      final f = (0.055 + 0.018 * math.sin(t * s.total * 34)) *
          math.sin(math.pi * (0.12 + 0.8 * j / 140));
      out.add(s.at(t) + s.normal(t) * sd * (s.hw(t) + f));
      inn.add(s.at(t));
    }
    canvas.drawPath(Path()..addPolygon([...out, ...inn.reversed], true),
        _fill(_light(c, 0.45)));
    canvas.drawPath(Path()..addPolygon(out, false),
        _stroke(edge.withValues(alpha: 0.8), 0.014));
  }
  canvas.drawPath(s.ribbon(), _fill(c));
  for (var d = 0.36; d < s.total * 0.96; d += 0.21) {
    canvas.drawPath(
        s.ribbon(from: s.tOf(d), to: s.tOf(d + 0.08)), _fill(_deep(c, 0.34)));
  }
  canvas.drawPath(s.ribbon(from: 0.05, k: 0.3),
      _fill(_light(c, 0.55).withValues(alpha: 0.55)));
  _round(canvas, s, shine: 0.35);
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.02));
  _atHead(canvas, s, () {
    for (final sd in const [-1.0, 1.0]) {
      final fin = Path()
        ..moveTo(-0.02, 0.13 * sd)
        ..quadraticBezierTo(-0.1, 0.28 * sd, -0.22, 0.23 * sd)
        ..quadraticBezierTo(-0.15, 0.17 * sd, -0.15, 0.1 * sd)
        ..close();
      canvas.drawPath(fin, _fill(_light(c, 0.45)));
      canvas.drawPath(fin, _stroke(edge, 0.016));
    }
    final h = _egg(0.17, 0.27, 0.17);
    canvas.drawPath(h, _fill(c));
    canvas.drawPath(h, _stroke(edge, 0.022));
    canvas.drawArc(const Rect.fromLTRB(0.1, -0.09, 0.24, 0.09), -1.3, 2.6,
        false, _stroke(edge, 0.016));
    _eyes(canvas, 0.03, 0.095, 0.06);
  });
}

void _serpentSnake(Canvas canvas, SnakeSpine s, Color c, int i) {
  const gold = Color(0xFFFFD166);
  final edge = _deep(c, 0.52);
  _snakeShadow(canvas, s, 0.16);
  canvas.drawPath(s.ribbon(), _fill(c));
  // Overlapping scales.
  canvas.save();
  canvas.clipPath(s.ribbon());
  var row = 0;
  for (var d = 0.26; d < s.total * 0.95; d += 0.085) {
    _atBody(canvas, s, s.tOf(d), (h) {
      for (final y in row.isEven
          ? const [-0.66, 0.0, 0.66]
          : const [-1.0, -0.33, 0.33, 1.0]) {
        final r = Rect.fromCenter(
            center: Offset(0, y * h), width: 0.1, height: h * 0.66);
        canvas.drawArc(r, -math.pi / 2, math.pi, true,
            _fill(_light(c, row % 3 == 0 ? 0.34 : 0.16)));
        canvas.drawArc(
            r, -math.pi / 2, math.pi, false, _stroke(_deep(c, 0.3), 0.011));
      }
    });
    row++;
  }
  canvas.restore();
  _round(canvas, s, shine: 0.22);
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.024));
  // Back plates.
  for (var d = 0.34; d < s.total * 0.86; d += 0.2) {
    _atBody(canvas, s, s.tOf(d), (h) {
      final p = Path()
        ..moveTo(-0.07, 0)
        ..quadraticBezierTo(0.0, -h * 0.75, 0.1, 0)
        ..quadraticBezierTo(0.0, h * 0.75, -0.07, 0);
      canvas.drawPath(p, _fill(gold));
      canvas.drawPath(p, _stroke(edge, 0.014));
    });
  }
  // A fluked tail.
  _atBody(canvas, s, 1, (_) {
    final p = Path()
      ..moveTo(-0.05, 0)
      ..quadraticBezierTo(0.03, -0.03, 0.12, -0.11)
      ..quadraticBezierTo(0.08, 0, 0.12, 0.11)
      ..quadraticBezierTo(0.03, 0.03, -0.05, 0);
    canvas.drawPath(p, _fill(gold));
    canvas.drawPath(p, _stroke(edge, 0.016));
  });
  _atHead(canvas, s, () {
    for (final sd in const [-1.0, 1.0]) {
      final fin = Path()
        ..moveTo(0.02, 0.12 * sd)
        ..lineTo(-0.08, 0.28 * sd)
        ..lineTo(-0.11, 0.19 * sd)
        ..lineTo(-0.21, 0.22 * sd)
        ..lineTo(-0.17, 0.12 * sd)
        ..lineTo(-0.16, 0.06 * sd)
        ..close();
      canvas.drawPath(fin, _fill(gold));
      canvas.drawPath(fin, _stroke(edge, 0.016));
    }
    final h = _wedge(0.17, 0.28, 0.18);
    canvas.drawPath(h, _fill(_light(c, 0.1)));
    canvas.drawPath(h, _stroke(edge, 0.024));
    for (final y in const [-0.04, 0.04]) {
      canvas.drawCircle(Offset(0.22, y), 0.014, _fill(edge));
    }
    _eyes(canvas, 0.05, 0.1, 0.056);
  });
}

void _tentacleSnake(Canvas canvas, SnakeSpine s0, Color c, int i) {
  final s = s0.withHalf(0.16);
  final edge = _deep(c, 0.48);
  _snakeShadow(canvas, s, 0.16);
  canvas.drawPath(s.ribbon(), _fill(c));
  // The pale underside down one edge, with its suckers.
  final l = <Offset>[], r = <Offset>[];
  for (var j = 0; j <= 120; j++) {
    final t = 0.05 + 0.95 * j / 120;
    l.add(s.at(t) + s.normal(t) * s.hw(t) * 0.1);
    r.add(s.at(t) + s.normal(t) * s.hw(t));
  }
  canvas.drawPath(
      Path()..addPolygon([...l, ...r.reversed], true), _fill(_light(c, 0.62)));
  for (var d = 0.3; d < s.total * 0.95;) {
    final t = s.tOf(d), w = s.hw(t);
    final o = s.at(t) + s.normal(t) * w * 0.55;
    canvas.drawCircle(o, w * 0.34, _fill(Colors.white));
    canvas.drawCircle(o, w * 0.34, _stroke(_deep(c, 0.15), 0.012));
    canvas.drawCircle(o, w * 0.13, _fill(_deep(c, 0.15)));
    d += 0.045 + w * 0.72;
  }
  canvas.drawPath(s.ribbon(), _stroke(edge, 0.024));
  // The octopus.
  _atHead(canvas, s, () {
    final h = Path()
      ..moveTo(-0.15, -0.1)
      ..cubicTo(-0.1, -0.27, 0.29, -0.27, 0.29, 0)
      ..cubicTo(0.29, 0.27, -0.1, 0.27, -0.15, 0.1)
      ..quadraticBezierTo(-0.19, 0, -0.15, -0.1)
      ..close();
    canvas.drawPath(h, _fill(c));
    for (final (o, q) in const [
      (Offset(0.2, -0.07), 0.026),
      (Offset(0.22, 0.04), 0.018),
      (Offset(0.15, 0.1), 0.022)
    ]) {
      canvas.drawCircle(o, q, _fill(_light(c, 0.35)));
    }
    canvas.drawPath(h, _stroke(edge, 0.024));
    _eyes(canvas, 0.02, 0.1, 0.066);
  });
}
