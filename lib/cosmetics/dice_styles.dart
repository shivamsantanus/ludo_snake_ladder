import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/board_skin.dart';

/// How the die looks. Each theme brings its own (F10; the player picks only
/// the theme). A style paints the whole die, body and pips, in the colour of
/// the player whose turn it is, so the die still shows whose turn it is.
///
/// The roll animation, the countdown ring and the 6 burst are added around it
/// by `DiceWidget`, so every style gets the same feel.
@immutable
abstract class DiceStyle {
  const DiceStyle();

  /// Paints the die into a [size] square for the player [color], showing
  /// [face] (1-6; 0 is the blank "not rolled yet" face).
  void paint(Canvas canvas, double size, Color color, int face);

  /// Classic: a chunky 3D die with a darker base and a gloss band.
  static const DiceStyle bevel = _BevelDice();

  /// Wood: wood stained the player colour, with cream pips.
  static const DiceStyle stained = _StainedDice();

  /// Neon: hollow neon-sign rings for the edge and the pips.
  static const DiceStyle tubes = _TubesDice();

  /// Candy: a candy-stripe die with white pips.
  static const DiceStyle striped = _StripedDice();

  /// Ocean: a pearly die with a player-colour border and pips.
  static const DiceStyle pearl = _PearlDice();
}

/// The equipped dice look, carried on the app theme next to the board skin
/// (read with `context.diceSkin`).
@immutable
class DiceSkin extends ThemeExtension<DiceSkin> {
  final DiceStyle style;

  const DiceSkin({this.style = DiceStyle.bevel});

  static const DiceSkin standard = DiceSkin();

  @override
  DiceSkin copyWith({DiceStyle? style}) => DiceSkin(style: style ?? this.style);

  /// Swaps the whole look at the halfway point; there's nothing to blend.
  @override
  DiceSkin lerp(DiceSkin? other, double t) =>
      other == null || t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) => other is DiceSkin && other.style == style;

  @override
  int get hashCode => style.hashCode;
}

extension DiceSkinContext on BuildContext {
  /// The equipped dice look; the standard (Classic) one when the theme has
  /// none (bare test apps).
  DiceSkin get diceSkin =>
      Theme.of(this).extension<DiceSkin>() ?? DiceSkin.standard;
}

/// Paints one die with a [DiceStyle]. `DiceWidget` and the previews use it.
class DicePainter extends CustomPainter {
  final DiceStyle style;
  final Color color;

  /// The face shown: 1-6, or 0 for blank.
  final int face;

  DicePainter({required this.style, required this.color, required this.face});

  @override
  void paint(Canvas canvas, Size size) =>
      style.paint(canvas, size.shortestSide, color, face);

  @override
  bool shouldRepaint(DicePainter old) =>
      old.style != style || old.color != color || old.face != face;
}

/// A thumbnail of a dice style: a red 6 and a blue 3 on [skin]'s table (the
/// theme's board skin when null). Used by the Settings pieces strip; F11's
/// shop can reuse it.
class DiceStylePreview extends StatelessWidget {
  final DiceStyle style;
  final double size;
  final BoardSkin? skin;

  const DiceStylePreview(
      {super.key, required this.style, this.size = 72, this.skin});

  @override
  Widget build(BuildContext context) {
    final skin = this.skin ?? context.boardSkin;
    final palette = context.palette;
    final die = size * 0.4;
    Widget one(Color c, int face, double dx, double dy) => Positioned(
          left: size * dx - die / 2,
          top: size * dy - die / 2,
          width: die,
          height: die,
          child: CustomPaint(
            painter: DicePainter(
                style: style, color: skin.tonePlayer(c), face: face),
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.16),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              skin.tableTop ?? palette.paper,
              skin.tableBottom ?? palette.paperDeep,
            ],
          ),
        ),
        child: Stack(
          children: [
            one(const Color(0xFFE53935), 6, 0.34, 0.36),
            one(const Color(0xFF1E88E5), 3, 0.66, 0.64),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared drawing
// ---------------------------------------------------------------------------

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

/// Dark pips on light colours (amber), white on the rest.
Color _on(Color c) =>
    c.computeLuminance() > 0.5 ? const Color(0xDD000000) : Colors.white;

/// Which of the nine 3x3 slots hold a pip, per face value.
const Map<int, List<int>> _slots = {
  1: [4],
  2: [0, 8],
  3: [0, 4, 8],
  4: [0, 2, 6, 8],
  5: [0, 2, 4, 6, 8],
  6: [0, 2, 3, 5, 6, 8],
};

/// Calls [draw] with each pip's centre and radius for [face] on an [s] die:
/// 15% padding, a 3x3 grid, each pip 60% of a cell (the pre-F10 layout).
void _pips(double s, int face, void Function(Offset c, double r) draw,
    {double scale = 1}) {
  final cell = s * 0.7 / 3;
  final r = cell * 0.3 * scale;
  for (final i in _slots[face] ?? const <int>[]) {
    draw(
      Offset(s * 0.15 + cell * (i % 3 + 0.5), s * 0.15 + cell * (i ~/ 3 + 0.5)),
      r,
    );
  }
}

RRect _body(double s, double radius) => RRect.fromRectAndRadius(
    Rect.fromLTWH(0, 0, s, s), Radius.circular(s * radius));

void _dropShadow(Canvas canvas, RRect body, double s) => canvas.drawRRect(
    body.shift(Offset(0, s * 0.04)),
    Paint()
      ..color = const Color(0x42000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.06));

Paint _fill(Color c) => Paint()..color = c;

Paint _grad(Rect r, List<Color> colors,
        {Alignment begin = Alignment.topLeft,
        Alignment end = Alignment.bottomRight,
        List<double>? stops}) =>
    Paint()
      ..shader =
          LinearGradient(begin: begin, end: end, colors: colors, stops: stops)
              .createShader(r);

Paint _stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..color = c;

// ---------------------------------------------------------------------------
// Styles
// ---------------------------------------------------------------------------

class _BevelDice extends DiceStyle {
  const _BevelDice();

  @override
  void paint(Canvas canvas, double s, Color c, int face) {
    // A darker base peeks out under the top face.
    final base = _body(s, 0.22);
    _dropShadow(canvas, base, s);
    canvas.drawRRect(base, _fill(_deep(c, 0.38)));
    final top = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, s, s * 0.9), Radius.circular(s * 0.22));
    canvas.drawRRect(
        top,
        _grad(top.outerRect, [_light(c, 0.28), c],
            begin: Alignment.topCenter, end: Alignment.bottomCenter));
    // Gloss band.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.1, s * 0.05, s * 0.8, s * 0.2),
            Radius.circular(s * 0.1)),
        _fill(Colors.white.withValues(alpha: 0.28)));
    final pip = _fill(_on(c));
    final shade = _fill(Colors.black.withValues(alpha: 0.18));
    canvas.save();
    canvas.translate(0, -s * 0.04); // centre the pips on the top face
    _pips(s, face, (o, r) {
      canvas.drawCircle(o + Offset(0, r * 0.25), r, shade);
      canvas.drawCircle(o, r, pip);
    });
    canvas.restore();
  }
}

class _StainedDice extends DiceStyle {
  const _StainedDice();

  static const Color _walnut = Color(0xFF7A4A22);

  @override
  void paint(Canvas canvas, double s, Color c, int face) {
    final body = _body(s, 0.16);
    _dropShadow(canvas, body, s);
    final stain = Color.lerp(c, _walnut, 0.32)!;
    canvas.drawRRect(
        body, _grad(body.outerRect, [_light(stain, 0.18), _deep(stain, 0.12)]));
    _grain(canvas, body, s);
    canvas.drawRRect(
        body.deflate(s * 0.012), _stroke(_deep(stain, 0.4), s * 0.03));
    final fill = _fill(const Color(0xFFFFF3DC));
    final rim = _stroke(const Color(0x66000000), s * 0.02);
    _pips(s, face, (o, r) {
      canvas.drawCircle(o, r, fill);
      canvas.drawCircle(o, r, rim);
    });
  }

  /// Soft wavy grain lines and a knot, clipped to the face. Fixed seed, so
  /// the grain doesn't shimmer between frames.
  static void _grain(Canvas canvas, RRect body, double s) {
    canvas.save();
    canvas.clipRRect(body);
    final rng = math.Random(5);
    final paint = _stroke(const Color(0x2E000000), s * 0.018);
    for (var i = 0; i < 7; i++) {
      final y0 = s * (0.08 + i * 0.14) + rng.nextDouble() * s * 0.04;
      final amp = s * (0.02 + rng.nextDouble() * 0.03);
      final path = Path()..moveTo(-2, y0);
      for (var x = 0.0; x <= s + 2; x += s / 12) {
        path.lineTo(x, y0 + math.sin(x / s * 5 + i) * amp);
      }
      canvas.drawPath(path, paint);
    }
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s * 0.74, s * 0.3),
            width: s * 0.16,
            height: s * 0.08),
        paint);
    canvas.restore();
  }
}

class _TubesDice extends DiceStyle {
  const _TubesDice();

  static const List<Color> _navy = [Color(0xFF1A2044), Color(0xFF0B0E1E)];

  @override
  void paint(Canvas canvas, double s, Color c, int face) {
    final body = _body(s, 0.22);
    final lit = _light(c, 0.3);
    canvas.drawRRect(body, _grad(body.outerRect, _navy));
    // The edge tube, with a soft glow from widening translucent strokes (no
    // blur filter).
    final tube = body.deflate(s * 0.08);
    for (final (w, a) in [(0.18, 0.08), (0.12, 0.14), (0.072, 0.22)]) {
      canvas.drawRRect(tube, _stroke(c.withValues(alpha: a), s * w));
    }
    canvas.drawRRect(tube, _stroke(lit, s * 0.045));
    _pips(s, face, (o, r) {
      canvas.drawCircle(o, r * 0.9, _stroke(c.withValues(alpha: 0.3), r * 0.9));
      canvas.drawCircle(o, r * 0.75, _stroke(lit, r * 0.42));
    }, scale: 1.05);
  }
}

class _StripedDice extends DiceStyle {
  const _StripedDice();

  @override
  void paint(Canvas canvas, double s, Color c, int face) {
    final body = _body(s, 0.28);
    _dropShadow(canvas, body, s);
    canvas.drawRRect(body, _fill(_light(c, 0.1)));
    canvas.save();
    canvas.clipRRect(body);
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = s * 0.09;
    for (var x = -s; x < s * 2; x += s * 0.24) {
      canvas.drawLine(Offset(x, s), Offset(x + s, 0), stripe);
    }
    canvas.restore();
    canvas.drawRRect(
        body.deflate(s * 0.015), _stroke(_deep(c, 0.15), s * 0.03));
    final pip = _fill(Colors.white);
    final rim = _stroke(_deep(c, 0.3), s * 0.025);
    _pips(s, face, (o, r) {
      canvas.drawCircle(o, r * 1.1, pip);
      canvas.drawCircle(o, r * 1.1, rim);
    });
  }
}

class _PearlDice extends DiceStyle {
  const _PearlDice();

  @override
  void paint(Canvas canvas, double s, Color c, int face) {
    final body = _body(s, 0.22);
    _dropShadow(canvas, body, s);
    canvas.drawRRect(
        body,
        _grad(body.outerRect,
            const [Color(0xFFFFFFFF), Color(0xFFE2F3F7), Color(0xFFF4E6EF)],
            stops: const [0, 0.55, 1]));
    canvas.drawRRect(body.deflate(s * 0.035), _stroke(c, s * 0.06));
    final pip = _fill(c);
    final shine = _fill(Colors.white.withValues(alpha: 0.6));
    _pips(s, face, (o, r) {
      canvas.drawCircle(o, r * 1.05, pip);
      canvas.drawCircle(o - Offset(r * 0.35, r * 0.35), r * 0.3, shine);
    });
  }
}
