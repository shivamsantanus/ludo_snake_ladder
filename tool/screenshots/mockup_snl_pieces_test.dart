// PICKED: all of them (2026-12-16), now in lib/cosmetics/{snake,ladder}_styles.dart.
//
// MOCKUP ONLY (F21): snake + ladder designs for the Snakes & Ladders board,
// three pairs per theme beside today's. A theme would bring its own snakes and
// ladders, as it already brings its tokens and dice. No app code.
//
//   flutter test tool/screenshots/mockup_snl_pieces_test.dart
//
// Output: screenshots/mockups/snl_pieces/<theme>.png. Each column is a real
// random board layout at phone size, with a close-up under it.
//
// Every snake keeps the game's own centreline (`_snakeAt` in the board view),
// so the swallow's lump still follows the body, and every piece stays about
// inside the footprint `BoardLayout.random` keeps clear (snake 0.46, ladder
// 0.20 cells each side of the line).
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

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

// ---------------------------------------------------------------------------
// Snake geometry (cell units)
// ---------------------------------------------------------------------------

class _Spine {
  final Offset head, tail;
  late final double len;
  late final Offset _dir, _perp;
  late final int _waves;
  late final List<double> _arc; // arc length at i / _n
  static const _n = 120;

  /// Widest half-width, in cells.
  final double half;

  _Spine(this.head, this.tail, {this.half = 0.15}) {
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

  _Spine withHalf(double h) => _Spine(head, tail, half: h);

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
      {double from = 0, double to = 1, double k = 1, Offset shift = Offset.zero}) {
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

const _sun = Offset(-0.55, -0.83);

void _snakeShadow(Canvas canvas, _Spine s, [double alpha = 0.2]) {
  final p = Path.combine(PathOperation.union, s.ribbon(),
      Path()..addOval(Rect.fromCircle(center: s.head, radius: 0.2)));
  canvas.drawPath(p.shift(const Offset(0.035, 0.055)),
      _fill(Colors.black.withValues(alpha: alpha)));
}

/// Rounds a filled body: a shaded lower side and a soft shine along the top.
void _round(Canvas canvas, _Spine s, {double shade = 0.2, double shine = 0.4}) {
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
void _atHead(Canvas canvas, _Spine s, void Function() draw) {
  final g = -s.tangent(0.01);
  canvas.save();
  canvas.translate(s.head.dx, s.head.dy);
  canvas.rotate(math.atan2(g.dy, g.dx));
  draw();
  canvas.restore();
}

/// Draws in a body frame at [t]: +x toward the tail.
void _atBody(Canvas canvas, _Spine s, double t, void Function(double hw) draw) {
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

// ---------------------------------------------------------------------------
// Ladder geometry: drawn in the ladder's own frame (origin at the foot, +x to
// the top, one unit = one cell). g = rail offset from the middle.
// ---------------------------------------------------------------------------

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

// ===========================================================================
// CLASSIC
// ===========================================================================

void _storybookSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _timberLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.14, wood = Color(0xFFBC7E46);
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.035, x + 0.035, -g, g, 0.02),
        _light(wood, 0.3), across: true, edge: _deep(wood, 0.5));
  }
  for (final y in const [-g, g]) {
    _solidBar(
        canvas, _bar(-0.12, len + 0.12, y - 0.042, y + 0.042, 0.035), wood);
    for (final x in _rungs(len)) {
      canvas.drawCircle(Offset(x, y), 0.016, _fill(_deep(wood, 0.55)));
    }
  }
}

void _diamondSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _paintedLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.032, x + 0.032, -g, g, 0.015),
        const Color(0xFFFFF3D6), across: true, edge: const Color(0xFF8C6A3A));
  }
  for (final y in const [-g, g]) {
    _solidBar(canvas, _bar(-0.12, len + 0.12, y - 0.04, y + 0.04, 0.04),
        const Color(0xFFD8402F), edge: const Color(0xFF7E1C12));
    _solidBar(canvas, _bar(-0.14, -0.04, y - 0.05, y + 0.05, 0.03),
        const Color(0xFF4A4A4A));
  }
}

void _coralSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _brassLadder(Canvas canvas, double len, BoardSkin k) {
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
      canvas.drawCircle(Offset(x - 0.012, y - 0.015), 0.018,
          _fill(const Color(0xFFFFF6CF)));
      canvas.drawCircle(Offset(x, y), 0.05, _stroke(edge, 0.014));
    }
  }
}

// ===========================================================================
// WOOD
// ===========================================================================

const _burnt = Color(0xFF4A2A12);
Color _stain(Color c) => _mix(c, const Color(0xFF9A6233), 0.45);

void _carvedSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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
      canvas.drawCircle(
          Offset(0.05, y), 0.028, _fill(const Color(0xFFF6DFA8)));
    }
  });
}

void _plankLadder(Canvas canvas, double len, BoardSkin k) {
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

void _toySnake(Canvas canvas, _Spine s0, Color c, int i, BoardSkin k) {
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
      canvas.drawRRect(_bar(-w / 2, w / 2, h * 0.35, h, r),
          _fill(const Color(0x22000000)));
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
    canvas.drawRect(
        const Rect.fromLTRB(-0.2, -0.2, -0.1, 0.2), _fill(maple));
    canvas.restore();
    canvas.drawRRect(h, _stroke(_burnt, 0.024));
    _eyes(canvas, 0.07, 0.085, 0.062);
  });
}

void _dowelLadder(Canvas canvas, double len, BoardSkin k) {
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
        const Color(0xFFEBC68C), edge: _burnt);
  }
}

void _vineSnake(Canvas canvas, _Spine s0, Color c, int i, BoardSkin k) {
  final s = s0.withHalf(0.125);
  _snakeShadow(canvas, s, 0.22);
  final vine = _mix(const Color(0xFF6F8F35), c, 0.35);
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
    _eyes(canvas, 0.05, 0.1, 0.055,
        white: const Color(0xFFFFE082), slit: true);
  });
}

void _branchLadder(Canvas canvas, double len, BoardSkin k) {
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
    canvas.drawPath(p.shift(const Offset(0, -0.014)),
        _stroke(_light(bark, 0.28), 0.014));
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

// ===========================================================================
// NEON
// ===========================================================================

const _cyan = Color(0xFF5FD3F3), _pink = Color(0xFFFF5FC8);
const _night = Color(0xFF0A0E1D);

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

void _tubeSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _tubeLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _glowPath(canvas, _seg(x, -g + 0.04, x, g - 0.04), _pink, 0.03);
  }
  for (final y in const [-g, g]) {
    _glowPath(canvas, _seg(-0.08, y, len + 0.08, y), _cyan, 0.036);
  }
}

void _ledSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _ledLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.145;
  for (final x in _rungs(len)) {
    _glowPath(canvas, _seg(x, -g + 0.06, x, g - 0.06),
        const Color(0xFFFFD84D), 0.03);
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

void _plasmaSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _liftLadder(Canvas canvas, double len, BoardSkin k) {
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

// ===========================================================================
// CANDY
// ===========================================================================

const _choc = Color(0xFF7A4630), _plum = Color(0xFF4A2A40);

void _stripeSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _caneLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.14;
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.034, x + 0.034, -g, g, 0.034),
        const Color(0xFFA8E6CF), across: true, edge: const Color(0xFF5DAF8E));
  }
  _caneRail(canvas, len, -g, const Color(0xFFF0476F));
  _caneRail(canvas, len, g, const Color(0xFFF0476F));
}

void _gummySnake(Canvas canvas, _Spine s0, Color c, int i, BoardSkin k) {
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
    canvas.drawCircle(s.at(t), r,
        _stroke(_deep(col, 0.15).withValues(alpha: 0.7), 0.014));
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
    final o =
        s.at(t) + s.normal(t) * s.hw(t) * (rng.nextDouble() * 1.8 - 0.9);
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

void _waferLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.14;
  for (final y in const [-g, g]) {
    _solidBar(
        canvas, _bar(-0.1, len + 0.1, y - 0.044, y + 0.044, 0.03), _choc,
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

void _gumballSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _liquoriceLadder(Canvas canvas, double len, BoardSkin k) {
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

// ===========================================================================
// OCEAN
// ===========================================================================

void _eelSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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
    canvas.drawPath(s.ribbon(from: s.tOf(d), to: s.tOf(d + 0.08)),
        _fill(_deep(c, 0.34)));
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

void _ropeLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.145, rope = Color(0xFFE2C48F), dark = Color(0xFF8A6A3C);
  for (final x in _rungs(len, 0.44)) {
    _solidBar(canvas, _bar(x - 0.045, x + 0.045, -0.195, 0.195, 0.02),
        const Color(0xFFA9774A), across: true, edge: const Color(0xFF5B3A1E));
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

void _serpentSnake(Canvas canvas, _Spine s, Color c, int i, BoardSkin k) {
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

void _coralLadder(Canvas canvas, double len, BoardSkin k) {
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

void _tentacleSnake(Canvas canvas, _Spine s0, Color c, int i, BoardSkin k) {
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
  canvas.drawPath(Path()..addPolygon([...l, ...r.reversed], true),
      _fill(_light(c, 0.62)));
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

void _pearlLadder(Canvas canvas, double len, BoardSkin k) {
  const g = 0.145;
  for (final x in _rungs(len)) {
    _solidBar(canvas, _bar(x - 0.03, x + 0.03, -g, g, 0.03),
        const Color(0xFF4FB6C9), across: true, edge: const Color(0xFF1F7287));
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

// ---------------------------------------------------------------------------
// Themes
// ---------------------------------------------------------------------------

typedef _SnakePaint = void Function(Canvas, _Spine, Color, int, BoardSkin);
typedef _LadderPaint = void Function(Canvas, double len, BoardSkin);

class _Look {
  final String code, snakeName, ladderName;
  final _SnakePaint snake;
  final _LadderPaint ladder;
  const _Look(
      this.code, this.snakeName, this.ladderName, this.snake, this.ladder);
}

const _classicLooks = [
  _Look('A', 'Storybook', 'Timber', _storybookSnake, _timberLadder),
  _Look('B', 'Diamondback', 'Painted', _diamondSnake, _paintedLadder),
  _Look('C', 'Coral bands', 'Brass', _coralSnake, _brassLadder),
];

const _themes = <(String, String, String, Brightness, List<_Look>)>[
  ('1_classic', 'classic', 'Classic', Brightness.light, _classicLooks),
  (
    '2_classic_night',
    'classic',
    'Classic (dark mode)',
    Brightness.dark,
    _classicLooks
  ),
  ('3_wood', 'wood', 'Wood', Brightness.light, [
    _Look('A', 'Carved', 'Nailed planks', _carvedSnake, _plankLadder),
    _Look('B', 'Toy blocks', 'Dyed dowels', _toySnake, _dowelLadder),
    _Look('C', 'Vine', 'Branches + twine', _vineSnake, _branchLadder),
  ]),
  ('4_neon', 'neon', 'Neon', Brightness.dark, [
    _Look('A', 'Glass tube', 'Neon tubes', _tubeSnake, _tubeLadder),
    _Look('B', 'LED chain', 'LED strips', _ledSnake, _ledLadder),
    _Look('C', 'Plasma', 'Lift beam', _plasmaSnake, _liftLadder),
  ]),
  ('5_candy', 'candy', 'Candy', Brightness.light, [
    _Look('A', 'Striped', 'Candy cane', _stripeSnake, _caneLadder),
    _Look('B', 'Gummy worm', 'Choc + wafer', _gummySnake, _waferLadder),
    _Look('C', 'Gumballs', 'Liquorice twist', _gumballSnake, _liquoriceLadder),
  ]),
  ('6_ocean', 'ocean', 'Ocean', Brightness.light, [
    _Look('A', 'Reef eel', 'Ship rope', _eelSnake, _ropeLadder),
    _Look('B', 'Sea serpent', 'Coral', _serpentSnake, _coralLadder),
    _Look('C', 'Tentacle', 'Pearls', _tentacleSnake, _pearlLadder),
  ]),
];

// ---------------------------------------------------------------------------
// The board and the sheet
// ---------------------------------------------------------------------------

Offset _centre(int number) {
  final n = number - 1, row = n ~/ 10, pos = n % 10;
  return Offset((row.isEven ? pos : 9 - pos) + 0.5, 9.5 - row);
}

void _ladderAt(
    Canvas canvas, _Look look, Offset foot, Offset top, BoardSkin skin) {
  final a = top - foot;
  void frame(void Function() draw) {
    canvas.save();
    canvas.translate(foot.dx, foot.dy);
    canvas.rotate(math.atan2(a.dy, a.dx));
    draw();
    canvas.restore();
  }

  if (skin.chrome != Brightness.dark) {
    canvas.save();
    canvas.translate(0.035, 0.05);
    frame(() {
      for (final y in const [-0.14, 0.14]) {
        canvas.drawLine(Offset(-0.08, y), Offset(a.distance + 0.08, y),
            _stroke(const Color(0x30000000), 0.08));
      }
    });
    canvas.restore();
  }
  frame(() => look.ladder(canvas, a.distance, skin));
}

void _text(Canvas canvas, String t, Offset at, double size, Color c,
    {Color? halo, FontWeight weight = FontWeight.w500}) {
  for (final paint in [if (halo != null) _stroke(halo, size * 0.35), _fill(c)]) {
    final p = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: size,
              fontWeight: weight,
              foreground: paint)),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, at);
  }
}

List<MapEntry<int, int>> _sorted(Map<int, int> m) =>
    m.entries.toList()..sort((a, b) => a.key.compareTo(b.key));

class _MockBoard extends CustomPainter {
  final BoardLayout layout;
  final BoardSkin skin;
  final _Look look;
  _MockBoard(this.layout, this.skin, this.look);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 10;
    for (var n = 1; n <= 100; n++) {
      final o = _centre(n) - const Offset(0.5, 0.5);
      final r = Rect.fromLTWH(o.dx * cell, o.dy * cell, cell, cell);
      final fill = switch (n) {
        1 => skin.snlStartFill,
        100 => skin.snlFinishFill,
        _ => (o.dx + o.dy).round().isEven ? skin.snlCellLight : skin.snlCellDark,
      };
      canvas.drawRect(r, _fill(fill));
      canvas.drawRect(r, _stroke(skin.snlCellLine, 1));
    }
    _text(canvas, 'START', Offset(cell * 0.1, cell * 9.7), cell * 0.13,
        skin.snlStartText, weight: FontWeight.bold);
    _text(canvas, 'FINISH', Offset(cell * 0.08, cell * 0.7), cell * 0.13,
        skin.snlFinishText, weight: FontWeight.bold);

    canvas.save();
    canvas.scale(cell);
    for (final e in _sorted(layout.ladders)) {
      _ladderAt(canvas, look, _centre(e.key), _centre(e.value), skin);
    }
    for (final (i, e) in _sorted(layout.snakes).indexed) {
      look.snake(canvas, _Spine(_centre(e.key), _centre(e.value)),
          skin.snlSnakes[i % skin.snlSnakes.length], i, skin);
    }
    canvas.restore();

    for (var n = 1; n <= 100; n++) {
      _text(canvas, '$n', (_centre(n) - const Offset(0.42, 0.44)) * cell,
          cell * 0.16, skin.snlNumber,
          halo: skin.snlNumberHalo);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// For the themed-board demo (mockup_boards_test.dart).

/// The mock board in look [look] (0-2 = A-C) of theme [file], painted with
/// [skin] (its cells may be see-through, to sit on a surface).
CustomPainter mockSnakesBoard(
        String file, int look, BoardLayout layout, BoardSkin skin) =>
    _MockBoard(
        layout, skin, _themes.firstWhere((t) => t.$1 == file).$5[look]);

/// The centre of a square, and a point [t] (0 head, 1 tail) along a snake,
/// both in cells.
Offset mockSquare(int number) => _centre(number);
Offset mockSnakePoint(int head, int tail, double t) =>
    _Spine(_centre(head), _centre(tail)).at(t);

/// Two snakes and a ladder at nearly three times board size.
class _CloseUp extends CustomPainter {
  final BoardSkin skin;
  final _Look look;
  _CloseUp(this.skin, this.look);

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 92.0;
    canvas.clipRect(Offset.zero & size);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 5; x++) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell),
            _fill((x + y).isEven ? skin.snlCellLight : skin.snlCellDark));
      }
    }
    canvas.scale(cell);
    look.snake(
        canvas,
        _Spine(const Offset(3.35, 0.62), const Offset(0.35, 0.72)),
        skin.snlSnakes[0],
        0,
        skin);
    look.snake(
        canvas,
        _Spine(const Offset(3.35, 1.5), const Offset(1.85, 1.95)),
        skin.snlSnakes[3],
        3,
        skin);
    _ladderAt(
        canvas, look, const Offset(0.25, 2.1), const Offset(1.6, 1.35), skin);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

const double _board = 344;

Widget _tokens(TokenStyle style) {
  const cell = _board / 10;
  Widget at(int n, Color c) {
    final o = _centre(n) * cell;
    return Positioned(
      left: o.dx - cell * 0.3,
      top: o.dy - cell * 0.3,
      width: cell * 0.6,
      height: cell * 0.6,
      child: style.buildDisc(c, cell * 0.6, TokenBoard.snakes),
    );
  }

  return Stack(children: [
    at(1, AppColors.playerBlue),
    at(35, AppColors.playerRed),
    at(58, AppColors.playerGreen),
    at(83, AppColors.playerAmber),
  ]);
}

const double _dpr = 2;
final _key = GlobalKey();

Directory _materialFontsDir() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    for (final p in [
      '${dir.path}/material_fonts',
      '${dir.path}/artifacts/material_fonts'
    ]) {
      if (Directory(p).existsSync()) return Directory(p);
    }
    dir = dir.parent;
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(File('${dir.path}/roboto-$w.ttf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  }
  await roboto.load();
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);

  // A full board as the game deals it (8 snakes, 8 ladders, no overlaps).
  final layout = [
    for (var seed = 1; seed < 60; seed++) BoardLayout.random(math.Random(seed))
  ].firstWhere((l) => l.snakes.length == 8 && l.ladders.length == 8);

  for (final (file, id, title, mode, looks) in _themes) {
    testWidgets('snl pieces $file', (tester) async {
      const size = Size(4 * _board + 5 * 20, 700);
      tester.view.physicalSize = size * _dpr;
      tester.view.devicePixelRatio = _dpr;
      addTearDown(tester.view.reset);

      final item = CosmeticCatalog.board(id);
      final skin = item.skinFor(mode);
      final dark = (skin.chrome ?? mode) == Brightness.dark;
      final ink = dark ? Colors.white : const Color(0xFF2B2620);
      final top = skin.tableTop ??
          (dark ? const Color(0xFF1C1915) : const Color(0xFFF6F2E8));
      final bottom = skin.tableBottom ??
          (dark ? const Color(0xFF15120F) : const Color(0xFFEBE4D4));
      TextStyle style(double s, FontWeight w, [double a = 1]) => TextStyle(
          fontFamily: 'Roboto',
          fontSize: s,
          fontWeight: w,
          color: ink.withValues(alpha: a));

      Widget today() => SnakeLadderBoardView(
          positions: const {},
          players: const [],
          snakes: layout.snakes,
          ladders: layout.ladders);

      Widget column(String head, String sub, Widget board, Widget close) =>
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: SizedBox(
              width: _board,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(head, style: style(19, FontWeight.bold)),
                    Text(sub, style: style(13, FontWeight.w500, 0.7)),
                    const SizedBox(height: 8),
                    SizedBox(
                        width: _board,
                        height: _board,
                        child: Stack(children: [
                          Positioned.fill(child: board),
                          Positioned.fill(
                              child: _tokens(item.tokenSkin.style)),
                        ])),
                    const SizedBox(height: 12),
                    SizedBox(width: _board, height: 220, child: close),
                  ]),
            ),
          );

      await tester.pumpWidget(RepaintBoundary(
        key: _key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(mode,
              skin: skin, tokens: item.tokenSkin, dice: item.diceSkin),
          home: Material(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, bottom],
                ),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Text(title, style: style(26, FontWeight.w900)),
                    ),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          column(
                              'Now',
                              'same shapes in every theme',
                              today(),
                              // Today's board at the close-ups' scale.
                              ClipRect(
                                child: OverflowBox(
                                  alignment: const Alignment(-1, 0.1),
                                  maxWidth: 920,
                                  maxHeight: 920,
                                  child: SizedBox(
                                      width: 920, height: 920, child: today()),
                                ),
                              )),
                          for (final l in looks)
                            column(
                                l.code,
                                'Snake: ${l.snakeName}   ·   Ladder: ${l.ladderName}',
                                CustomPaint(
                                    painter: _MockBoard(layout, skin, l)),
                                CustomPaint(painter: _CloseUp(skin, l))),
                        ]),
                  ]),
            ),
          ),
        ),
      ));
      await tester.pump();
      await expectLater(
          find.byKey(_key),
          matchesGoldenFile(
              '../../screenshots/mockups/snl_pieces/$file.png'));
    });
  }
}
