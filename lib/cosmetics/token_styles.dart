import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'token_skin.dart';

/// A [TokenStyle] drawn by a painter: sized to `size` on Ludo, filling the
/// box it's given on Snakes & Ladders (as the boards expect).
abstract class PaintedTokenStyle extends TokenStyle {
  const PaintedTokenStyle();

  /// Paints the piece in [color] into [size] (a square).
  void paint(Canvas canvas, Size size, Color color);

  @override
  Widget buildDisc(Color color, double size, TokenBoard board) {
    final painted = CustomPaint(painter: _TokenStylePainter(this, color));
    return board == TokenBoard.ludo
        ? SizedBox(width: size, height: size, child: painted)
        : SizedBox.expand(child: painted);
  }
}

class _TokenStylePainter extends CustomPainter {
  final PaintedTokenStyle style;
  final Color color;

  _TokenStylePainter(this.style, this.color);

  @override
  void paint(Canvas canvas, Size size) => style.paint(canvas, size, color);

  @override
  bool shouldRepaint(covariant _TokenStylePainter old) =>
      old.style != style || old.color != color;
}

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

/// Gem: a cut octagon on a white mount, its facets lit from the top-left.
class GemTokenStyle extends PaintedTokenStyle {
  const GemTokenStyle();

  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    List<Offset> ring(double rad) => [
          for (var i = 0; i < 8; i++)
            c +
                Offset(math.cos(math.pi / 8 + i * math.pi / 4),
                        math.sin(math.pi / 8 + i * math.pi / 4)) *
                    rad
        ];
    final outer = ring(r * 0.98), facets = ring(r * 0.86), table = ring(r * 0.55);
    canvas.drawPath(
        Path()..addPolygon(outer, true), Paint()..color = Colors.white);
    for (var i = 0; i < 8; i++) {
      final j = (i + 1) % 8;
      // Facets facing the top-left light are lighter.
      final mid = math.pi / 8 + (i + 0.5) * math.pi / 4;
      final lit = (math.cos(mid - math.pi * 1.25) + 1) / 2;
      canvas.drawPath(
        Path()..addPolygon([facets[i], facets[j], table[j], table[i]], true),
        Paint()
          ..color = Color.lerp(_deep(color, 0.3), _light(color, 0.35), lit)!,
      );
    }
    final top = Path()..addPolygon(table, true);
    canvas.drawPath(top, Paint()..color = color);
    canvas.drawPath(
      top,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          colors: [
            Colors.white.withValues(alpha: 0.6),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.55)),
    );
  }
}

/// Neon: a dark disc with a bright tube of the player's colour and a lit
/// star. The glow is stacked translucent strokes, never a blur (see
/// [TokenStyle]).
class NeonTokenStyle extends PaintedTokenStyle {
  const NeonTokenStyle();

  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF14142A));
    final tube = _light(color, 0.25);
    for (final (width, alpha) in [(0.34, 0.18), (0.22, 0.35), (0.12, 1.0)]) {
      canvas.drawCircle(
        c,
        r * 0.78,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * width
          ..color = tube.withValues(alpha: alpha),
      );
    }
    canvas.drawCircle(
      c,
      r * 0.78,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.04
        ..color = Colors.white.withValues(alpha: 0.9),
    );
    _star(canvas, c, r * 0.42, Paint()..color = tube.withValues(alpha: 0.35));
    _star(canvas, c, r * 0.34, Paint()..color = _light(color, 0.55));
  }

  static void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path..close(), paint);
  }
}
