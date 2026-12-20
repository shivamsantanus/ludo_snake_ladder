import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// A place medal (F16, "D · Rosette" picked 2026-12-12): a gold, silver or
/// bronze rosette with a saw-tooth edge, a laurel round the place number,
/// and two notched ribbon tails in [ribbon] (the player's colour). Without
/// [ribbon] it is the bare medal (the player card's avatar). [size] is the
/// square it fills. Painted, so it stays crisp from the yard down to a card.
class PlaceMedal extends StatelessWidget {
  final int place;
  final double size;
  final Color? ribbon;

  const PlaceMedal({
    super.key,
    required this.place,
    required this.size,
    this.ribbon,
  });

  /// The medal's main metal colour: gold, silver, bronze (4th and later stay
  /// bronze; only reachable if a future mode lets everyone finish).
  static Color metal(int place) => _metals[place.clamp(1, 3)]![2];

  /// "1st", "2nd", "3rd", "4th".
  static String ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };

  /// Per place: highlight, light, mid, dark, deep.
  static const Map<int, List<Color>> _metals = {
    1: [
      Color(0xFFFFF6C2),
      Color(0xFFF6D873),
      Color(0xFFD5A534),
      Color(0xFF8E6516),
      Color(0xFF5A400C),
    ],
    2: [
      Color(0xFFFFFFFF),
      Color(0xFFE6EBEF),
      Color(0xFFB3BCC3),
      Color(0xFF6C767E),
      Color(0xFF454D54),
    ],
    3: [
      Color(0xFFFFE3C6),
      Color(0xFFE9AA73),
      Color(0xFFBF783C),
      Color(0xFF7A431E),
      Color(0xFF512C13),
    ],
  };

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${ordinal(place)} place',
        child: CustomPaint(
          key: const ValueKey('place-medal-disc'),
          size: Size.square(size),
          painter: _RosettePainter(
            metal: _metals[place.clamp(1, 3)]!,
            place: place,
            ribbon: ribbon,
          ),
        ),
      );
}

class _RosettePainter extends CustomPainter {
  final List<Color> metal; // hi, light, mid, dark, deep
  final int place;
  final Color? ribbon;
  _RosettePainter(
      {required this.metal, required this.place, required this.ribbon});

  /// A metallic sheen across [r]: bands of light and dark on a diagonal.
  Shader _sheen(Rect r, {bool flip = false}) => LinearGradient(
        begin: flip ? Alignment.bottomRight : Alignment.topLeft,
        end: flip ? Alignment.topLeft : Alignment.bottomRight,
        colors: [
          metal[2],
          metal[0],
          metal[1],
          metal[2],
          metal[3],
          metal[2],
          metal[1],
        ],
        stops: const [0, 0.18, 0.32, 0.5, 0.72, 0.88, 1],
      ).createShader(r);

  /// The saw-tooth edge: 40 points alternating between [r] and 0.9 [r].
  static Path _sawtooth(Offset c, double r) {
    final p = Path();
    const n = 40;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final q = c + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.9);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  /// Two notched tails hanging from behind the medal.
  void _tails(Canvas canvas, Offset c, double r, Color colour) {
    final main = Paint()..color = colour;
    final shade = Paint()..color = Color.lerp(colour, Colors.black, 0.28)!;
    final stripe = Paint()
      ..color = Color.lerp(colour, Colors.white, 0.35)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, r * 0.05);
    final w = r * 0.5, len = r * 1.55;
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(c.dx + side * r * 0.2, c.dy + r * 0.35);
      canvas.rotate(side * 0.42);
      final tail = Path()
        ..moveTo(-w / 2, 0)
        ..lineTo(w / 2, 0)
        ..lineTo(w / 2, len)
        ..lineTo(0, len - w * 0.42)
        ..lineTo(-w / 2, len)
        ..close();
      canvas.drawPath(tail, side < 0 ? main : shade);
      for (final x in [-w * 0.28, w * 0.28]) {
        canvas.drawLine(Offset(x, 0), Offset(x, len - w * 0.2), stripe);
      }
      canvas.restore();
    }
  }

  /// A laurel branch on each side of [c] at radius [r], leaves of length
  /// [leaf], open at the top and bottom.
  void _laurel(Canvas canvas, Offset c, double r, double leaf) {
    final fill = Paint()..color = metal[3];
    final edge = Paint()
      ..color = metal[1]
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, leaf * 0.12);
    final stemPaint = Paint()
      ..color = metal[3]
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, leaf * 0.18);
    const from = 115.0, to = 245.0;
    for (final side in const [1.0, -1.0]) {
      final stem = Path();
      for (var d = from; d <= to; d += 4) {
        final a = (side > 0 ? d : 180 - d) * math.pi / 180;
        final q = c + Offset(math.cos(a), math.sin(a)) * r;
        d == from ? stem.moveTo(q.dx, q.dy) : stem.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(stem, stemPaint);
      for (var d = from + 8; d <= to; d += 17) {
        final a = (side > 0 ? d : 180 - d) * math.pi / 180;
        final q = c + Offset(math.cos(a), math.sin(a)) * r;
        final tangent = a + (side > 0 ? -math.pi / 2 : math.pi / 2);
        for (final out in const [1.0, -1.0]) {
          canvas.save();
          canvas.translate(q.dx, q.dy);
          canvas.rotate(tangent + out * 0.55 * side);
          final rect = Rect.fromCenter(
              center: Offset(leaf * 0.55, 0),
              width: leaf * 1.1,
              height: leaf * 0.48);
          canvas.drawOval(rect, fill);
          canvas.drawOval(rect, edge);
          canvas.restore();
        }
      }
    }
  }

  /// The place number, engraved: a light copy just below a deep one.
  void _number(Canvas canvas, Offset c, double fontSize) {
    TextPainter layout(Color colour) => TextPainter(
          text: TextSpan(
            text: '$place',
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              height: 1,
              color: colour,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
    final light = layout(metal[0]);
    final deep = layout(metal[4]);
    final at = c - Offset(deep.width / 2, deep.height / 2);
    light.paint(canvas, at + Offset(0, fontSize * 0.06));
    deep.paint(canvas, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final tails = ribbon;
    // With tails the medal sits high so they hang below it in the square.
    final c =
        tails == null ? size.center(Offset.zero) : Offset(s / 2, s * 0.38);
    final r = tails == null ? s * 0.48 : s * 0.32;
    if (tails != null) _tails(canvas, c, r, tails);

    final box = Rect.fromCircle(center: c, radius: r);
    // Drop shadow, dark edge, sheen face, then a recessed centre.
    canvas.drawPath(_sawtooth(c + Offset(0, r * 0.06), r),
        Paint()..color = Colors.black.withValues(alpha: 0.28));
    canvas.drawPath(_sawtooth(c, r), Paint()..color = metal[4]);
    canvas.drawPath(_sawtooth(c, r * 0.95), Paint()..shader = _sheen(box));
    canvas.drawCircle(c, r * 0.8, Paint()..color = metal[3]);
    canvas.drawCircle(c, r * 0.77, Paint()..shader = _sheen(box));
    final inner = r * 0.66;
    canvas.drawCircle(c, inner, Paint()..shader = _sheen(box, flip: true));
    canvas.drawCircle(
      c,
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.7, r * 0.035)
        ..color = metal[3],
    );
    _laurel(canvas, c, inner * 0.8, inner * 0.24);
    _number(canvas, c, inner);
  }

  @override
  bool shouldRepaint(_RosettePainter old) =>
      old.place != place || old.ribbon != ribbon || old.metal != metal;
}
