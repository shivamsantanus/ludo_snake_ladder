import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// How a knocked-out Ludo token goes home. All take the engine's own
/// `captureDelay`, so no look makes a turn longer.
enum KnockMotion {
  /// A jolt, then one spinning arc across the board.
  fly,

  /// Sinks where it was hit and surfaces in its yard.
  sink,

  /// Fades out where it was hit and back in at its yard.
  flicker,
}

/// A theme's small effects (F22), on both games: a hit (a Ludo capture, a
/// token leaving a snake's tail) and a ladder climb. Part of the theme; there
/// is no setting for them.
///
/// The user's rules (2026-12-17): small, mostly inside the square, and see
/// through. They never change how long a move takes.
enum MoveEffects {
  /// Classic: a comic star burst; gold stars up the ladder.
  stars,

  /// Wood: a crack, chips and leaves; leaves up the ladder.
  chips,

  /// Neon: a spark, and the token flickers home; the rungs light up.
  spark(KnockMotion.flicker),

  /// Candy: a syrup splat and sprinkles; sugar up the ladder.
  sprinkles,

  /// Ocean: a splash, and the token sinks home; bubbles up the ladder.
  splash(KnockMotion.sink);

  final KnockMotion knock;
  const MoveEffects([this.knock = KnockMotion.fly]);

  /// How long the longest part of a hit or a climb shows, in seconds.
  static const double life = 1.4;

  /// The effects' unit, in squares, and how solid they are.
  static const double _size = 0.42;
  double get _hitOpacity => this == splash ? 0.75 : 0.55;
  static const double _climbOpacity = 0.7;

  /// Paints a hit at [at] (squares of [cell] pixels), [s] seconds in:
  /// [front] is the part over the tokens, else the part on the board.
  void paintHit(Canvas canvas, Offset at, double cell, double s, Color color,
      {required bool front}) {
    if (s < 0 || s > life) return;
    canvas.save();
    canvas.translate(at.dx * cell, at.dy * cell);
    canvas.scale(cell * _size);
    final ink = _Ink(_hitOpacity);
    front
        ? _hitOver(canvas, ink, this, s, color)
        : _hitUnder(canvas, ink, this, s, color);
    canvas.restore();
  }

  /// Paints the climb from [foot] to [top], [s] seconds after the token
  /// reached the foot (at the game's own 710 ms a climb).
  void paintClimb(
      Canvas canvas, Offset foot, Offset top, double cell, double s) {
    if (foot == top) return;
    canvas.save();
    canvas.scale(cell);
    _climbFx(canvas, const _Ink(_climbOpacity), this, foot, top, s);
    canvas.restore();
  }
}

/// Plays a board's [MoveEffects]. The board starts them as its tokens move and
/// shows them with two [MoveFxLayer]s, one under the tokens and one over.
/// Idle (no ticks, nothing painted) between effects.
class MoveFx extends ChangeNotifier {
  late final Ticker _ticker;
  final List<_Play> _plays = [];
  double _now = 0;

  MoveFx(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Whether anything is playing (or waiting to).
  bool get playing => _plays.isNotEmpty;

  /// Plays [look]'s hit on the square centred on [at], [after] a wait.
  void hit(MoveEffects look, Offset at, Color color,
          {Duration after = Duration.zero}) =>
      _add(_Play(look, at, null, color, after.inMicroseconds / 1e6, 1));

  /// Plays [look]'s climb from [foot] to [top] for a climb that takes [time].
  void climb(MoveEffects look, Offset foot, Offset top, Duration time) {
    if (time <= Duration.zero) return;
    _add(_Play(look, foot, top, Colors.transparent, 0,
        0.71 / (time.inMicroseconds / 1e6)));
  }

  // Called while the board builds, so it doesn't notify: the next tick does.
  void _add(_Play play) {
    if (!_ticker.isActive) {
      _now = 0;
      _ticker.start();
    }
    play.start += _now;
    _plays.add(play);
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    _plays.removeWhere((p) => p.at(_now) > MoveEffects.life);
    if (_plays.isEmpty) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Play {
  final MoveEffects look;
  final Offset from;

  /// The ladder's top; null for a hit.
  final Offset? to;
  final Color color;
  double start;
  final double rate;
  _Play(this.look, this.from, this.to, this.color, this.start, this.rate);

  double at(double now) => (now - start) * rate;
}

/// One layer of a [MoveFx], over the whole board.
class MoveFxLayer extends StatelessWidget {
  final MoveFx fx;

  /// One square in logical pixels.
  final double cell;

  /// Over the tokens, or under them.
  final bool front;

  const MoveFxLayer(
      {super.key, required this.fx, required this.cell, required this.front});

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(painter: _MoveFxPainter(fx, cell, front)),
        ),
      );
}

class _MoveFxPainter extends CustomPainter {
  final MoveFx fx;
  final double cell;
  final bool front;
  _MoveFxPainter(this.fx, this.cell, this.front) : super(repaint: fx);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in fx._plays) {
      final s = p.at(fx._now);
      if (p.to case final top?) {
        if (!front) p.look.paintClimb(canvas, p.from, top, cell, s);
      } else {
        p.look.paintHit(canvas, p.from, cell, s, p.color, front: front);
      }
    }
  }

  @override
  bool shouldRepaint(_MoveFxPainter old) =>
      old.fx != fx || old.cell != cell || old.front != front;
}

/// Paints at a share of each colour's own opacity (a group `saveLayer` would
/// do it too, at a cost on slow phones).
class _Ink {
  final double opacity;
  const _Ink(this.opacity);

  Paint fill(Color c) => Paint()..color = c.withValues(alpha: c.a * opacity);
  Paint stroke(Color c, double w) => fill(c)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;
Color _a(Color c, double alpha) => c.withValues(alpha: alpha.clamp(0.0, 1.0));
double _c01(double v) => v.clamp(0.0, 1.0);
double _outCubic(double u) => 1 - math.pow(1 - _c01(u), 3).toDouble();
double _smooth(double u) => _c01(u) * _c01(u) * (3 - 2 * _c01(u));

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

/// The part under the tokens: what happens to the board itself.
void _hitUnder(
    Canvas canvas, _Ink ink, MoveEffects look, double s, Color victim) {
  if (s < 0 || s > 1.4) return;
  switch (look) {
    case MoveEffects.splash:
      for (var i = 0; i < 4; i++) {
        final p = (s - i * 0.13) / 0.9;
        if (p <= 0 || p >= 1) continue;
        final r = 0.35 + 1.1 * _outCubic(p);
        canvas.drawCircle(
            Offset.zero,
            r,
            ink.stroke(
                _a(const Color(0xFF075C8C), 0.45 * (1 - p)), 0.2 * (1 - p)));
        canvas.drawCircle(
            Offset.zero,
            r - 0.05,
            ink.stroke(
                _a(Colors.white, 0.95 * (1 - p)), 0.11 * (1 - p) + 0.01));
      }
      final f = _c01(s / 0.2) * (1 - _c01((s - 0.5) / 0.7));
      for (var i = 0; i < 14; i++) {
        final a = i * 2.4,
            r = 0.3 + 0.75 * _outCubic(s / 0.6) * ((i * 7) % 5 + 3) / 7;
        canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * r, 0.2 * f + 0.001,
            ink.fill(_a(Colors.white, 0.75 * f)));
      }
    case MoveEffects.chips:
      final k = 1 - _c01((s - 0.8) / 0.5);
      final g = _outCubic(s / 0.12);
      final rng = math.Random(4);
      for (var i = 0; i < 7; i++) {
        var a = i * 2 * math.pi / 7 + rng.nextDouble() * 0.5, o = Offset.zero;
        final pts = [o];
        for (var j = 0; j < 4; j++) {
          a += (rng.nextDouble() - 0.5) * 1.1;
          o += Offset(math.cos(a), math.sin(a)) *
              (0.2 + rng.nextDouble() * 0.2) *
              g;
          pts.add(o);
        }
        final p = Path()..addPolygon(pts, false);
        canvas.drawPath(p.shift(const Offset(0.03, 0.04)),
            ink.stroke(_a(const Color(0xFFFFE3B8), 0.7 * k), 0.06));
        canvas.drawPath(
            p, ink.stroke(_a(const Color(0xFF3A1E0A), 0.95 * k), 0.075));
      }
      final p = _c01(s / 0.6);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        canvas.drawCircle(
            Offset(math.cos(a), math.sin(a)) * (0.5 + 0.7 * _outCubic(p)),
            0.12 + 0.25 * p,
            ink.fill(_a(const Color(0xFFE9CFA3), 0.5 * (1 - p))));
      }
    case MoveEffects.spark:
      for (var i = 0; i < 2; i++) {
        final p = (s - i * 0.14) / 0.55;
        if (p <= 0 || p >= 1) continue;
        final r = 0.4 + 1.0 * _outCubic(p);
        final hex = Path()
          ..addPolygon([
            for (var j = 0; j < 6; j++)
              Offset(math.cos(j * math.pi / 3 + p),
                      math.sin(j * math.pi / 3 + p)) *
                  r
          ], true);
        final c = i == 0 ? const Color(0xFF5FD3F3) : victim;
        for (final (w, a) in const [(0.4, 0.15), (0.2, 0.3), (0.07, 1.0)]) {
          canvas.drawPath(hex, ink.stroke(_a(c, a * (1 - p)), w));
        }
      }
    case MoveEffects.sprinkles:
      // A syrup splat that soaks away.
      final g = _outCubic(s / 0.16), k = 1 - _c01((s - 0.7) / 0.6);
      final splat = Path();
      const lobes = 10;
      for (var i = 0; i <= 80; i++) {
        final a = i / 80 * 2 * math.pi;
        final r = g *
            (0.8 +
                0.34 * math.sin(a * lobes) * (0.6 + 0.4 * math.sin(a * 3 + 1)));
        final o = Offset(math.cos(a), math.sin(a)) * r;
        i == 0 ? splat.moveTo(o.dx, o.dy) : splat.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(splat.shift(const Offset(0.03, 0.06)),
          ink.fill(_a(const Color(0xFF9C2355), 0.35 * k)));
      canvas.drawPath(splat, ink.fill(_a(const Color(0xFFFF4F8B), 0.95 * k)));
      for (var i = 0; i < 7; i++) {
        final a = i * 0.9 + 0.4;
        canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * (1.35 * g), 0.1,
            ink.fill(_a(const Color(0xFFFF4F8B), 0.95 * k)));
      }
      canvas.drawOval(const Rect.fromLTRB(-0.5, -0.5, 0.05, -0.28),
          ink.fill(_a(Colors.white, 0.6 * k)));
    case MoveEffects.stars:
      final p = _c01(s / 0.5);
      if (p < 1) {
        canvas.drawCircle(Offset.zero, 0.5 + 0.9 * _outCubic(p),
            ink.stroke(_a(victim, 0.9 * (1 - p)), 0.22 * (1 - p)));
      }
  }
}

/// The part that flies up over the tokens.
void _hitOver(
    Canvas canvas, _Ink ink, MoveEffects look, double s, Color victim) {
  if (s < 0 || s > 1.5) return;
  // Bits thrown up and out, falling back to the board.
  void throwBits(int n, double out, double up, double life,
      void Function(int i, Offset at, double p, double spin) draw,
      {int seed = 1}) {
    final rng = math.Random(seed);
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * (i + rng.nextDouble() * 0.7) / n;
      final v = 0.68 * out * (0.55 + 0.6 * rng.nextDouble());
      final h = 0.6 * up * (0.5 + 0.7 * rng.nextDouble());
      final spin = (rng.nextDouble() - 0.5) * 14;
      final p = s / (life * (0.75 + 0.35 * rng.nextDouble()));
      if (p >= 1) continue;
      final at = Offset(math.cos(a) * v * _outCubic(p),
          math.sin(a) * v * 0.6 * _outCubic(p) - h * 4 * p * (1 - p));
      // Fewer, chunkier bits: fine ones vanish at this size.
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(1.5);
      draw(i, Offset.zero, p, spin * s);
      canvas.restore();
    }
  }

  switch (look) {
    case MoveEffects.splash:
      // The crown of water, then the column in its middle.
      final p = s / 0.52;
      if (p < 1) {
        final h = math.sin(math.pi * math.pow(p, 0.7)) * 1.35;
        final w = 0.55 + 0.45 * _outCubic(p);
        for (final (scale, c) in const [
          (1.0, Color(0xFF1E9CCB)),
          (0.82, Color(0xFF7FE0F2)),
          (0.6, Color(0xFFFFFFFF))
        ]) {
          final crown = Path()..moveTo(-w * 0.8, 0.12);
          const spikes = 7;
          for (var i = 0; i < spikes; i++) {
            final x0 = -w + 2 * w * i / (spikes - 1);
            final tall = h * scale * (0.62 + 0.38 * ((i * 5 + 2) % 4) / 3);
            final lean = x0 * 0.45;
            crown
              ..quadraticBezierTo(
                  x0 * 0.9 - 0.06, -tall * 0.35, x0 + lean, -tall)
              ..quadraticBezierTo(x0 * 0.9 + 0.1, -tall * 0.3,
                  x0 * 0.85 + w / (spikes - 1) * 0.9, -tall * 0.22);
          }
          crown
            ..lineTo(w * 0.8, 0.12)
            ..quadraticBezierTo(0, 0.42, -w * 0.8, 0.12)
            ..close();
          canvas.drawPath(crown, ink.fill(_a(c, 0.85 * (1 - p * p))));
        }
      }
      throwBits(12, 1.9, 1.7, 0.85, (i, at, q, _) {
        final r = (0.07 + 0.05 * (i % 4)) * (1 - 0.5 * q);
        canvas.drawCircle(
            at, r, ink.fill(_a(const Color(0xFF2BA9D6), 0.9 * (1 - q * q))));
        canvas.drawCircle(at + Offset(-r * 0.2, -r * 0.25), r * 0.62,
            ink.fill(_a(Colors.white, 0.95 * (1 - q * q))));
      });
    case MoveEffects.chips:
      throwBits(10, 1.9, 1.5, 0.95, (i, at, q, spin) {
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(spin + i);
        final a = 1 - _c01((q - 0.7) / 0.3);
        if (i % 5 == 4) {
          // A leaf, shaken loose.
          final leaf = Path()
            ..moveTo(-0.22, 0)
            ..quadraticBezierTo(0, -0.2, 0.22, 0)
            ..quadraticBezierTo(0, 0.2, -0.22, 0);
          canvas.drawPath(leaf, ink.fill(_a(const Color(0xFF7FB03C), a)));
          canvas.drawLine(const Offset(-0.22, 0), const Offset(0.16, 0),
              ink.stroke(_a(const Color(0xFF41641A), a), 0.03));
        } else {
          final l = 0.12 + 0.05 * (i % 3);
          final chip = Path()
            ..addPolygon([
              Offset(-l, -0.05),
              Offset(l * 0.7, -0.08),
              Offset(l, 0.03),
              Offset(-l * 0.6, 0.08)
            ], true);
          canvas.drawPath(
              chip,
              ink.fill(_a(
                  const [
                    Color(0xFFE3B679),
                    Color(0xFFB97B43),
                    Color(0xFF8A5528)
                  ][i % 3],
                  a)));
          canvas.drawPath(
              chip, ink.stroke(_a(const Color(0xFF4A2A12), a), 0.025));
        }
        canvas.restore();
      }, seed: 7);
    case MoveEffects.spark:
      final f = 1 - _c01(s / 0.2);
      if (f > 0) {
        final b = Rect.fromCircle(center: Offset.zero, radius: 1.5);
        canvas.drawOval(
            b,
            Paint()
              ..shader = RadialGradient(colors: [
                _a(Colors.white, f * ink.opacity),
                _a(const Color(0xFF8FE9FF), 0.6 * f * ink.opacity),
                const Color(0x008FE9FF)
              ], stops: const [
                0,
                0.35,
                1
              ]).createShader(b));
      }
      // Lightning, a new jagged path every other frame.
      if (s < 0.42) {
        final rng = math.Random((s * 18).floor() + 3);
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3 + rng.nextDouble() * 0.6;
          final d = Offset(math.cos(a), math.sin(a)), n = Offset(-d.dy, d.dx);
          final len = 0.8 + rng.nextDouble() * 0.5;
          final bolt = Path()
            ..addPolygon([
              for (var j = 0; j <= 6; j++)
                d * (len * j / 6) +
                    n * (j == 0 || j == 6 ? 0 : (rng.nextDouble() - 0.5) * 0.5)
            ], false);
          final c = i.isEven ? const Color(0xFF5FD3F3) : victim;
          final k = 1 - s / 0.42;
          canvas.drawPath(bolt, ink.stroke(_a(c, 0.3 * k), 0.26));
          canvas.drawPath(bolt, ink.stroke(_a(c, k), 0.1));
          canvas.drawPath(bolt, ink.stroke(_a(Colors.white, k), 0.045));
        }
      }
      throwBits(12, 2.0, 0.6, 0.7, (i, at, q, _) {
        final r = 0.12 * (1 - q) + 0.02;
        canvas.drawRect(Rect.fromCircle(center: at, radius: r * 1.9),
            ink.fill(_a(victim, 0.2 * (1 - q))));
        canvas.drawRect(
            Rect.fromCircle(center: at, radius: r),
            ink.fill(_a(
                i.isEven ? _light(victim, 0.4) : const Color(0xFF8FE9FF),
                1 - q * q)));
      }, seed: 5);
    case MoveEffects.sprinkles:
      throwBits(14, 2.0, 1.7, 1.0, (i, at, q, spin) {
        final a = 1 - _c01((q - 0.75) / 0.25);
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(spin + i);
        final c = _sprinkle[i % 5];
        if (i % 6 == 5) {
          canvas.drawPath(_star(Offset.zero, 0.19), ink.fill(_a(c, a)));
          canvas.drawPath(_star(Offset.zero, 0.19),
              ink.stroke(_a(_deep(c, 0.25), a), 0.025));
        } else if (i % 6 == 2) {
          canvas.drawCircle(Offset.zero, 0.13, ink.fill(_a(c, a)));
          canvas.drawCircle(
              Offset.zero, 0.13, ink.stroke(_a(_deep(c, 0.25), a), 0.025));
          canvas.drawCircle(
              const Offset(-0.04, -0.05), 0.035, ink.fill(_a(Colors.white, a)));
        } else {
          canvas.drawLine(const Offset(-0.11, 0), const Offset(0.11, 0),
              ink.stroke(_a(_deep(c, 0.25), a), 0.12));
          canvas.drawLine(const Offset(-0.11, 0), const Offset(0.11, 0),
              ink.stroke(_a(c, a), 0.085));
        }
        canvas.restore();
      }, seed: 2);
    case MoveEffects.stars:
      // A comic-book burst.
      final grow = s < 0.14
          ? 1.25 * _outCubic(s / 0.14)
          : 1.25 - 0.25 * _smooth((s - 0.14) / 0.1);
      final k = 1 - _c01((s - 0.48) / 0.2);
      if (k > 0) {
        canvas.save();
        canvas.translate(0, -0.1);
        canvas.rotate(-0.14);
        canvas.scale(0.78 * grow * (0.7 + 0.3 * k));
        for (final (r, c) in const [
          (1.5, Color(0xFF3A2A12)),
          (1.4, Color(0xFFE53935)),
          (1.14, Color(0xFFFFC83D)),
          (0.86, Color(0xFFFFF6D6))
        ]) {
          canvas.drawPath(
              _star(Offset.zero, r, points: 11, k: 0.66), ink.fill(_a(c, k)));
        }
        canvas.restore();
      }
      throwBits(8, 2.1, 0.9, 0.8, (i, at, q, spin) {
        final c = i.isEven ? const Color(0xFFFFC83D) : victim;
        canvas.drawPath(_star(at, 0.2 * (1 - 0.5 * q), turn: spin),
            ink.fill(_a(c, 1 - q * q)));
      }, seed: 9);
  }
}

/// The climb, by look: small marks left on the ladder as the token passes
/// (bubbles, leaves, lit rungs, sugar, gold stars), then a small ring and a
/// few more at the top. In cells; [s] seconds after reaching the foot. Runs in
/// the game's own zip: crouch 110 ms, flight 340 ms, landing 260 ms.
void _climbFx(Canvas canvas, _Ink ink, MoveEffects look, Offset foot,
    Offset top, double s) {
  if (s < 0.1 || s > 1.2) return;
  final axis = top - foot, dir = axis / axis.distance;
  final perp = Offset(-dir.dy, dir.dx);
  // A mark at [o], [p] through its life, [i]th in line.
  void mark(Offset o, double p, int i) {
    final a = 1 - p * p, g = math.min(1.0, p * 6);
    switch (look) {
      case MoveEffects.splash:
        final at = o + Offset(0.05 * math.sin(p * 9 + i), -0.3 * p);
        final r = (0.06 + 0.025 * (i % 3)) * g;
        canvas.drawCircle(
            at, r, ink.fill(_a(const Color(0xFFBDF2FF), 0.6 * a)));
        canvas.drawCircle(at, r, ink.stroke(_a(Colors.white, a), 0.025));
        canvas.drawCircle(at + Offset(-r * 0.35, -r * 0.35), r * 0.25,
            ink.fill(_a(Colors.white, a)));
      case MoveEffects.chips:
        canvas.save();
        canvas.translate(o.dx + 0.1 * math.sin(p * 5 + i), o.dy + 0.2 * p);
        canvas.rotate(i * 1.3 + p * 3);
        canvas.drawPath(
            Path()
              ..moveTo(-0.11 * g, 0)
              ..quadraticBezierTo(0, -0.11 * g, 0.11 * g, 0)
              ..quadraticBezierTo(0, 0.11 * g, -0.11 * g, 0),
            ink.fill(_a(
                i.isEven ? const Color(0xFF7FB03C) : const Color(0xFFC9A03A),
                a)));
        canvas.restore();
      case MoveEffects.spark:
        // The rungs light up.
        for (final (w, k) in const [(0.17, 0.25), (0.09, 0.5), (0.035, 1.0)]) {
          canvas.drawLine(
              o - perp * 0.12,
              o + perp * 0.12,
              ink.stroke(
                  _a(k == 1 ? Colors.white : const Color(0xFF6BFFE0), k * a),
                  w));
        }
      case MoveEffects.sprinkles:
        canvas.drawPath(
            _star(o + Offset(0, -0.1 * p), 0.14 * g * (1 - 0.4 * p),
                points: 4, k: 0.25, turn: p),
            ink.fill(_a(
                const [
                  Colors.white,
                  Color(0xFFFFC93C),
                  Color(0xFFFF6F9F)
                ][i % 3],
                a)));
      case MoveEffects.stars:
        canvas.drawPath(
            _star(o + Offset(0, -0.1 * p), 0.12 * g * (1 - 0.4 * p),
                turn: p * 2),
            ink.fill(_a(const Color(0xFFF2B01E), a)));
    }
  }

  final n = math.max(4, (axis.distance / 0.42).round());
  for (var i = 0; i < n; i++) {
    final q = (i + 0.5) / n;
    // When the token (cubic ease in and out) passes this rung.
    final u = q < 0.5
        ? math.pow(q / 4, 1 / 3).toDouble()
        : 1 - math.pow(2 * (1 - q), 1 / 3) / 2;
    final p = (s - 0.11 - 0.34 * u) / 0.45;
    if (p <= 0 || p >= 1) continue;
    final side = look == MoveEffects.spark ? 0.0 : (i.isEven ? 0.09 : -0.09);
    mark(foot + axis * q + perp * side, p, i);
  }
  final p = (s - 0.45) / 0.5;
  if (p > 0 && p < 1) {
    final c = switch (look) {
      MoveEffects.splash => Colors.white,
      MoveEffects.chips => const Color(0xFFFFE3B8),
      MoveEffects.spark => const Color(0xFF6BFFE0),
      MoveEffects.sprinkles => const Color(0xFFFF6F9F),
      MoveEffects.stars => const Color(0xFFF2B01E),
    };
    canvas.drawCircle(top, 0.3 + 0.25 * _outCubic(p),
        ink.stroke(_a(c, 1 - p), 0.07 * (1 - p)));
    if (look != MoveEffects.spark) {
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + 0.3;
        mark(
            top + Offset(math.cos(a), math.sin(a)) * (0.3 + 0.2 * _outCubic(p)),
            p,
            i);
      }
    }
  }
}
