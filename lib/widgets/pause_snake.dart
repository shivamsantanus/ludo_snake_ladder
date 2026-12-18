import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart' show AppRadii;
import '../theme/board_skin.dart';

/// What the snake behind the pause card does (F20). The user kept all three:
/// each pause [deal]s one at random.
enum PauseSnake {
  /// Pops out from behind the card, looks round, blinks and ducks away: over
  /// the top edge, then hanging from the bottom one.
  peek,

  /// Crosses the screen corner to corner, passing under the card, then
  /// another comes the other way.
  slither,

  /// Crawls round the card's edge, stopping on top to look at you.
  round;

  static PauseSnake? _last;

  /// A random one, never the same twice running.
  static PauseSnake deal([math.Random? random]) {
    final left = [for (final s in values) if (s != _last) s];
    return _last = left[(random ?? math.Random()).nextInt(left.length)];
  }
}

/// [child] (the pause card) with a snake living behind it. The snake takes
/// the board theme's own snake colours in a shuffled order and changes colour
/// as it goes: a new one each time it comes out, or a slow fade on each lap
/// ([PauseSnake.round] never leaves the screen). With the system's "remove
/// animations" it holds one pose.
class PauseSnakeBehind extends StatefulWidget {
  final PauseSnake snake;
  final Widget child;

  /// Shuffles the colours; a test or render seeds it.
  final math.Random? random;

  const PauseSnakeBehind({
    super.key,
    required this.snake,
    required this.child,
    this.random,
  });

  @override
  State<PauseSnakeBehind> createState() => _PauseSnakeBehindState();
}

class _PauseSnakeBehindState extends State<PauseSnakeBehind>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _time = ValueNotifier(0);
  late final Ticker _ticker;
  List<Color>? _colors;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
        (e) => _time.value = e.inMicroseconds / Duration.microsecondsPerSecond);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colors ??= [...context.boardSkin.snlSnakes]..shuffle(widget.random);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _ticker.stop();
      _time.value = PauseSnakePainter.stillAt(widget.snake);
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            // Its own layer: only the snake repaints each frame, not the card
            // or the game behind.
            child: RepaintBoundary(
              child: CustomPaint(
                painter: PauseSnakePainter(
                  snake: widget.snake,
                  time: _time,
                  colors: _colors!,
                  screen: screen,
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Paints the snake round a card that fills the canvas (it draws outside its
/// own bounds). [time] is in seconds and never wraps; the moves repeat every
/// [loop].
class PauseSnakePainter extends CustomPainter {
  static const double loop = 10;

  final PauseSnake snake;
  final ValueNotifier<double> time;
  final List<Color> colors;

  /// The screen's size, the card being in its middle.
  final Size screen;

  PauseSnakePainter({
    required this.snake,
    required this.time,
    required this.colors,
    required this.screen,
  }) : super(repaint: time);

  /// A moment that looks right as a still picture.
  static double stillAt(PauseSnake snake) => switch (snake) {
        PauseSnake.peek => 3.2,
        PauseSnake.slither => 1.2,
        PauseSnake.round => 1.45,
      };

  /// The colour of the [i]th appearance: round the shuffled palette, so it
  /// always differs from the one before.
  Color _color(int i) => colors[i % colors.length];

  @override
  void paint(Canvas canvas, Size size) {
    final card = Offset.zero & size;
    final lap = time.value ~/ loop;
    final t = time.value - lap * loop;
    switch (snake) {
      case PauseSnake.peek:
        _peek(canvas, card, t, _color(2 * lap), top: true);
        _peek(canvas, card, t - 5, _color(2 * lap + 1), top: false);
      case PauseSnake.slither:
        _slither(canvas, card, t, _color(2 * lap), down: false);
        _slither(canvas, card, t - 5, _color(2 * lap + 1), down: true);
      case PauseSnake.round:
        // Through the hues between, not through grey.
        final color = HSVColor.lerp(HSVColor.fromColor(_color(lap)),
            HSVColor.fromColor(_color(lap + 1)), _ease(_ramp(t, 5, 7)))!;
        _round(canvas, card, t, color.toColor());
    }
  }

  /// Up over the top-right edge, or hanging under the bottom-left one (the
  /// same move turned half round). [t] runs 0–4.6 while it's out.
  void _peek(Canvas canvas, Rect card, double t, Color color,
      {required bool top}) {
    if (t < 0.2 || t > 4.6) return;
    // Out in two goes: the eyes first, a wary pause, then the rest.
    final out = 0.42 * _ease(_ramp(t, 0.2, 0.6)) +
        0.58 * Curves.easeOutBack.transform(_ramp(t, 1.1, 1.6)) -
        _ease(_ramp(t, 4.1, 4.45));
    if (out <= 0) return;
    const w = 25.0;
    // Kept low enough to stay off the ad above.
    final curl = _ease(_ramp(t, 1.15, 1.75)) * (1 - _ease(_ramp(t, 3.9, 4.2)));
    final sway = math.sin((t - 1.6) * 2.2) * curl;
    canvas.save();
    if (top) {
      canvas.translate(card.right - 78, card.top);
    } else {
      canvas.translate(card.left + 78, card.bottom);
      canvas.rotate(math.pi);
    }
    const base = Offset(0, 46);
    final head = Offset(-14 * curl + 7 * sway, 34 - 70 * out);
    final facing = -math.pi / 2 - (1.95 + 0.16 * sway) * curl;
    final back = Offset(math.cos(facing), math.sin(facing));
    _drawSnake(
      canvas,
      _bezier(head, head - back * 30, base + Offset(26 * curl, -50), base),
      w: w,
      color: color,
      facing: facing,
      taper: false,
      blink: _blink(t, const [0.8, 2.1, 2.4, 3.5]),
      tongue: _flick(t, const [2.75]),
      look: math.sin((t - 1.6) * 2.2),
    );
    canvas.restore();
  }

  /// Corner to corner: the body follows exactly where the head went. The high
  /// end stays just above the card, clear of the ad.
  void _slither(Canvas canvas, Rect card, double t, Color color,
      {required bool down}) {
    if (t < 0 || t > 5) return;
    final out = math.max(0.0, (screen.width - card.width) / 2) + 30;
    final below = ((screen.height - card.height) / 2 - 60).clamp(20.0, 150.0);
    final high = card.top - 60, low = card.bottom + below;
    final a = Offset(card.left - out, down ? high : low);
    final b = Offset(card.right + out, down ? low : high);
    final axis = b - a;
    final dir = axis / axis.distance, side = Offset(-dir.dy, dir.dx);
    Offset path(double d) => a + dir * d + side * (20 * math.sin(d / 27));
    const len = 300.0;
    final head = (axis.distance + len + 40) * (t / 4.8);
    _drawSnake(canvas, _trail(path, head, len),
        w: 23,
        color: color,
        facing: (path(head + 3) - path(head - 3)).direction,
        blink: _blink(t, const [0.7, 3.0, 3.3]),
        tongue: _flick(t, const [1.0, 2.6, 3.5]));
  }

  /// One lap of the card's edge every loop, with a stop on top.
  void _round(Canvas canvas, Rect card, double t, Color color) {
    final edge = Path()
      ..addRRect(RRect.fromRectAndRadius(
          card.inflate(15), const Radius.circular(AppRadii.card + 15)));
    final m = edge.computeMetrics().first;
    Offset path(double d) {
      final tan = m.getTangentForOffset(d % m.length)!;
      final v = tan.vector;
      return tan.position + Offset(v.dy, -v.dx) * (3.2 * math.sin(d / 15));
    }

    // Where along the edge is the stop: the top, right of the pause badge.
    var stop = 0.0, best = double.infinity;
    for (var d = 0.0; d < m.length; d += 2) {
      final e = (m.getTangentForOffset(d)!.position -
              Offset(card.center.dx + 62, card.top - 15))
          .distance;
      if (e < best) (stop, best) = (d, e);
    }
    const rest = 3.2; // seconds it stays
    final still = t < rest;
    final lap = Curves.easeInOutSine.transform(_ramp(t, rest, loop));
    final head = stop + m.length * (1 + lap);
    final up = still ? _ease(_ramp(t, 0.1, 0.5)) * (1 - _ease(_ramp(t, 2.7, 3.1))) : 0.0;
    final along = (path(head + 3) - path(head - 3)).direction;
    final spine = _trail(path, head, 330);
    // Stopped: the head lifts off the edge and turns to face you.
    if (up > 0) {
      for (var i = 0; i < spine.length && i < 18; i++) {
        final k = _ease(1 - i / 18);
        spine[i] += Offset(4 * k, -30 * k) * up;
      }
    }
    _drawSnake(canvas, spine,
        w: 19 + 3 * up,
        color: color,
        facing: along + (math.pi * 0.5 + 0.14 * math.sin(t * 3)) * up,
        blink: _blink(t, const [0.9, 1.15, 2.3, 5.2, 7.6]),
        tongue: _flick(t, const [1.55, 4.4, 6.6, 8.8]),
        look: up * math.sin(t * 3));
  }

  @override
  bool shouldRepaint(PauseSnakePainter old) =>
      old.snake != snake ||
      old.time != time ||
      old.colors != colors ||
      old.screen != screen;
}

// ---------------------------------------------------------------------------
// Drawing
// ---------------------------------------------------------------------------

double _ramp(double t, double a, double b) => ((t - a) / (b - a)).clamp(0, 1);
double _ease(double u) => u * u * (3 - 2 * u);

/// 0 open → 1 shut → 0, one blink starting at each of [at].
double _blink(double t, List<double> at) {
  for (final a in at) {
    final u = (t - a) / 0.22;
    if (u > 0 && u < 1) return math.sin(u * math.pi);
  }
  return 0;
}

/// The tongue's reach: two quick flicks starting at each of [at].
double _flick(double t, List<double> at) {
  for (final a in at) {
    final u = (t - a) / 0.6;
    if (u > 0 && u < 1) return math.sin(u * 2 * math.pi).abs();
  }
  return 0;
}

/// Draws a snake along [spine] (head first). [w] is its full thickness and
/// [taper] whether the far end is a tail (or just goes behind the card).
/// [facing] is where the head points, in radians.
void _drawSnake(
  Canvas canvas,
  List<Offset> spine, {
  required double w,
  required Color color,
  required double facing,
  bool taper = true,
  double blink = 0,
  double tongue = 0,
  double look = 0,
}) {
  final dark = Color.lerp(color, Colors.black, 0.38)!;
  final light = Color.lerp(color, Colors.white, 0.32)!;
  final n = spine.length;
  final at = <double>[0];
  for (var i = 1; i < n; i++) {
    at.add(at.last + (spine[i] - spine[i - 1]).distance);
  }
  final total = at.last;
  if (total > 1) {
    double half(double d) {
      final neck = 0.39 + 0.11 * _ease((d / (w * 3)).clamp(0, 1));
      if (!taper) return w * neck;
      final left = ((total - d) / (total * 0.55)).clamp(0.0, 1.0);
      return w * neck * (0.08 + 0.92 * math.sin(left * math.pi / 2));
    }

    Offset normal(int i) {
      final a = spine[math.max(0, i - 1)], b = spine[math.min(n - 1, i + 1)];
      final d = (b - a).distance;
      return d == 0 ? const Offset(0, 1) : Offset(-(b - a).dy, (b - a).dx) / d;
    }

    final l = <Offset>[], r = <Offset>[];
    for (var i = 0; i < n; i++) {
      final o = normal(i) * half(at[i]);
      l.add(spine[i] + o);
      r.add(spine[i] - o);
    }
    final body = Path()..addPolygon([...l, ...r.reversed], true);
    canvas.drawPath(body.shift(const Offset(2, 4)),
        Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawPath(body, Paint()..color = color);
    // Saddles: darker bands fixed to the body, so they travel with it.
    canvas.save();
    canvas.clipPath(body);
    for (var d = w * 1.7; d < total; d += w * 1.25) {
      final i = at.indexWhere((x) => x >= d);
      if (i < 1) break;
      final h = half(d);
      final dir = spine[i] - spine[i - 1];
      canvas.save();
      canvas.translate(spine[i].dx, spine[i].dy);
      canvas.rotate(dir.direction);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: w * 0.62, height: h * 1.5),
          Paint()..color = dark.withValues(alpha: 0.45));
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: w * 0.3, height: h * 0.8),
          Paint()..color = light.withValues(alpha: 0.75));
      canvas.restore();
    }
    // A soft shine along one side.
    final shine = Path();
    for (var i = 0; i < n; i++) {
      final p = spine[i] - normal(i) * (half(at[i]) * 0.6);
      i == 0 ? shine.moveTo(p.dx, p.dy) : shine.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        shine,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.13
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: 0.28));
    canvas.restore();
    canvas.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.09
          ..strokeJoin = StrokeJoin.round
          ..color = dark);
  }

  // The head, in its own frame: +x is forward.
  canvas.save();
  canvas.translate(spine.first.dx, spine.first.dy);
  canvas.rotate(facing);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w * 0.09
    ..strokeCap = StrokeCap.round
    ..color = dark;
  if (tongue > 0.02) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.12
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE53935);
    final end = w * (1.3 + 0.75 * tongue);
    canvas.drawLine(Offset(w * 1.1, 0), Offset(end, 0), p);
    final fork = w * 0.32 * tongue;
    canvas.drawLine(Offset(end, 0), Offset(end + fork, fork * 0.8), p);
    canvas.drawLine(Offset(end, 0), Offset(end + fork, -fork * 0.8), p);
  }
  final head = Path()
    ..moveTo(-w * 0.5, 0)
    ..cubicTo(-w * 0.5, -w * 0.75, w * 0.25, -w * 1.0, w * 0.75, -w * 0.62)
    ..cubicTo(w * 1.3, -w * 0.45, w * 1.3, w * 0.45, w * 0.75, w * 0.62)
    ..cubicTo(w * 0.25, w * 1.0, -w * 0.5, w * 0.75, -w * 0.5, 0)
    ..close();
  canvas.drawPath(
      head,
      Paint()
        ..shader = ui.Gradient.radial(Offset(w * 0.3, 0), w * 1.1,
            [Color.lerp(color, Colors.white, 0.18)!, color]));
  for (final s in const [-1.0, 1.0]) {
    canvas.drawCircle(Offset(w * 0.78, w * 0.4 * s), w * 0.15,
        Paint()..color = const Color(0xFFFF8A80).withValues(alpha: 0.65));
    canvas.drawCircle(
        Offset(w * 1.02, w * 0.14 * s), w * 0.045, Paint()..color = dark);
  }
  canvas.drawPath(head, line);
  for (final s in const [-1.0, 1.0]) {
    final c = Offset(w * 0.28, w * 0.46 * s);
    final r = w * 0.36;
    final ball = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(ball, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipPath(ball);
    final pupil = c + Offset(r * 0.25, r * 0.4 * look);
    canvas.drawCircle(pupil, r * 0.55, Paint()..color = const Color(0xFF22201C));
    canvas.drawCircle(pupil + Offset(-r * 0.2, -r * 0.2), r * 0.18,
        Paint()..color = Colors.white);
    // The lid closes from the back of the head forward.
    if (blink > 0) {
      canvas.drawRect(Rect.fromLTWH(c.dx - r, c.dy - r, 2 * r * blink, 2 * r),
          Paint()..color = Color.lerp(color, Colors.white, 0.1)!);
      final x = c.dx - r + 2 * r * blink;
      canvas.drawLine(Offset(x, c.dy - r), Offset(x, c.dy + r), line);
    }
    canvas.restore();
    canvas.drawPath(ball, line);
  }
  canvas.restore();
}

/// The points behind a head that has travelled [head] along [path].
List<Offset> _trail(Offset Function(double d) path, double head, double len) =>
    [for (var d = 0.0; d <= len; d += 3) path(head - d)];

List<Offset> _bezier(Offset a, Offset b, Offset c, Offset d) => [
      for (var i = 0; i <= 40; i++)
        () {
          final t = i / 40, u = 1 - t;
          return a * (u * u * u) +
              b * (3 * u * u * t) +
              c * (3 * u * t * t) +
              d * (t * t * t);
        }()
    ];
