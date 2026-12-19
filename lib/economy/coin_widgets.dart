import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Coin colours, shared by the coin, the chip and the shop's buy buttons.
class CoinColors {
  CoinColors._();

  static const gold = Color(0xFFF2B01E);

  /// Ink on a [gold] button.
  static const onGold = Color(0xFF3A2A00);
}

/// The coin icon (user, F11): a flat gold coin with a raised rupee sign.
/// The ₹ is painted as a shape, not a font glyph, so it looks the same on
/// every phone whatever fonts it has.
class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: const _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter();

  static const _rim = Color(0xFFFFC928);
  static const _rimEdge = Color(0xFFF0A800);
  static const _face = Color(0xFFF7A20C);
  static const _faceLight = Color(0xFFFBB424);
  static const _groove = Color(0xFFE48F00);
  static const _sign = Color(0xFFFFCE2E);
  static const _signShadow = Color(0xFFD27F00);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s / 2;

    // Rim, with a thin darker edge.
    canvas.drawCircle(c, r, Paint()..color = _rimEdge);
    canvas.drawCircle(c, r * 0.94, Paint()..color = _rim);

    // Face: orange-gold, its upper-right part a shade lighter (a flat
    // highlight split on the diagonal), inside a darker groove.
    final faceR = r * 0.76;
    canvas.drawCircle(c, faceR + r * 0.05, Paint()..color = _groove);
    canvas.drawCircle(c, faceR, Paint()..color = _face);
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
      Paint()..color = _faceLight,
    );
    canvas.restore();

    // ₹: a shadow first, then the raised sign on top.
    final h = s * 0.5;
    final w = h * 0.64;
    final origin = Offset(c.dx - w / 2, c.dy - h / 2);
    _rupee(canvas, origin + Offset(s * 0.025, s * 0.03), w, h, _signShadow);
    _rupee(canvas, origin, w, h, _sign);
  }

  /// The rupee sign in a [w] × [h] box at [o]: two bars across the top, a
  /// bowl from the top bar curving back to the left, and a diagonal leg.
  void _rupee(Canvas canvas, Offset o, double w, double h, Color color) {
    Offset p(double x, double y) => o + Offset(x * w, y * h);
    final stroke = h * 0.12;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    final half = stroke / 2 / h;
    canvas.drawLine(p(0, half), p(1, half), paint);
    canvas.drawLine(p(0, 0.34), p(1, 0.34), paint);
    final a = p(0.02, half), b = p(0.34, half);
    final c1 = p(0.92, half), c2 = p(0.92, 0.6), d = p(0.34, 0.6);
    final e = p(0.06, 0.6), f = p(0.74, 1);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, d.dx, d.dy)
        ..lineTo(e.dx, e.dy)
        ..lineTo(f.dx, f.dy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CoinPainter oldDelegate) => false;
}

/// The balance as a pill: coin + number, nothing else (user, F11: no arrow
/// wherever the balance shows). Tappable when [onTap] is set.
class CoinChip extends StatelessWidget {
  final int amount;
  final VoidCallback? onTap;
  const CoinChip({super.key, required this.amount, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: CoinColors.gold.withValues(alpha: 0.7), width: 1.4),
        boxShadow: kSoftShadow,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const CoinIcon(size: 22),
        const SizedBox(width: 6),
        Text(
          '$amount',
          style: TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
      ]),
    );
    return Semantics(
      label: '$amount coins',
      button: onTap != null,
      excludeSemantics: true,
      child: onTap == null
          ? chip
          : GestureDetector(
              key: const ValueKey('coin-chip'), onTap: onTap, child: chip),
    );
  }
}

/// Inline "🪙 250", e.g. a price.
class CoinAmount extends StatelessWidget {
  final int amount;
  final Color color;
  final double fontSize;
  final double coinSize;
  const CoinAmount(this.amount,
      {super.key, required this.color, this.fontSize = 14, this.coinSize = 16});

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        CoinIcon(size: coinSize),
        const SizedBox(width: 4),
        Text(
          '$amount',
          style: TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ]);
}
