import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/ludo/ludo_models.dart';
import '../theme/app_theme.dart';
import '../theme/board_skin.dart';

/// A thumbnail of a board skin: a mini Ludo board (yards, track, home lanes,
/// centre) on the skin's table colour. Used by the board-theme picker; the
/// F11 shop can reuse it.
class BoardThemePreview extends StatelessWidget {
  final BoardSkin skin;
  final double size;

  /// Draw the theme's table round the board. Off, the board alone fills the
  /// tile (the backdrop previews put it on their own background).
  final bool table;

  const BoardThemePreview(
      {super.key, required this.skin, this.size = 72, this.table = true});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CustomPaint(
      size: Size.square(size),
      painter: _PreviewPainter(
        skin: skin,
        tableTop: skin.tableTop ?? palette.paper,
        tableBottom: skin.tableBottom ?? palette.paperDeep,
        table: table,
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  final BoardSkin skin;
  final Color tableTop;
  final Color tableBottom;
  final bool table;

  _PreviewPainter({
    required this.skin,
    required this.tableTop,
    required this.tableBottom,
    required this.table,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Offset.zero & size;
    if (table) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(outer, Radius.circular(size.width * 0.16)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tableTop, tableBottom],
          ).createShader(outer),
      );
    }

    // The board, inset on the table (or filling the tile without one).
    final side = size.width * (table ? 0.78 : 1.0);
    final origin = Offset((size.width - side) / 2, (size.height - side) / 2);
    final cell = side / 15;
    final board = origin & Size.square(side);
    final rr = RRect.fromRectAndRadius(board, Radius.circular(cell * 0.9));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(board, Paint()..color = skin.surface.base);
    canvas.drawRect(board, Paint()..color = skin.ludoTrack);

    Rect cells(int row, int col, int rows, int cols) => Rect.fromLTWH(
        origin.dx + col * cell, origin.dy + row * cell, cols * cell, rows * cell);
    Color player(LudoColor c) => skin.tonePlayer(c.color);

    // Track lines: the cross arms' cell grid.
    final line = Paint()
      ..color = skin.ludoLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5, cell * 0.08);
    for (var i = 0; i <= 15; i++) {
      final d = i * cell;
      canvas.drawLine(origin + Offset(6 * cell, d), origin + Offset(9 * cell, d), line);
      canvas.drawLine(origin + Offset(d, 6 * cell), origin + Offset(d, 9 * cell), line);
    }
    for (var i = 6; i <= 9; i++) {
      final d = i * cell;
      canvas.drawLine(origin + Offset(d, 0), origin + Offset(d, side), line);
      canvas.drawLine(origin + Offset(0, d), origin + Offset(side, d), line);
    }

    // Home lanes.
    canvas.drawRect(cells(7, 1, 1, 5), Paint()..color = player(LudoColor.red));
    canvas.drawRect(cells(1, 7, 5, 1), Paint()..color = player(LudoColor.green));
    canvas.drawRect(cells(7, 9, 1, 5), Paint()..color = player(LudoColor.yellow));
    canvas.drawRect(cells(9, 7, 5, 1), Paint()..color = player(LudoColor.blue));

    // Yards with their inner boxes.
    void yard(LudoColor c, int row, int col) {
      canvas.drawRect(cells(row, col, 6, 6), Paint()..color = player(c));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            cells(row + 1, col + 1, 4, 4), Radius.circular(cell * 0.6)),
        Paint()..color = skin.ludoYardBox,
      );
      final dot = Paint()..color = player(c);
      for (final (dr, dc) in [(2, 2), (2, 4), (4, 2), (4, 4)]) {
        canvas.drawCircle(
          Offset(origin.dx + (col + dc) * cell, origin.dy + (row + dr) * cell),
          cell * 0.5,
          dot,
        );
      }
    }

    yard(LudoColor.red, 0, 0);
    yard(LudoColor.green, 0, 9);
    yard(LudoColor.yellow, 9, 9);
    yard(LudoColor.blue, 9, 0);

    // Centre triangles + medallion.
    final c = origin + Offset(7.5 * cell, 7.5 * cell);
    final a = origin + Offset(6 * cell, 6 * cell);
    final b = origin + Offset(9 * cell, 6 * cell);
    final d = origin + Offset(9 * cell, 9 * cell);
    final e = origin + Offset(6 * cell, 9 * cell);
    void tri(Offset p, Offset q, LudoColor color) => canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy)
          ..lineTo(q.dx, q.dy)
          ..lineTo(c.dx, c.dy)
          ..close(),
        Paint()..color = player(color));
    tri(a, e, LudoColor.red);
    tri(a, b, LudoColor.green);
    tri(b, d, LudoColor.yellow);
    tri(e, d, LudoColor.blue);
    canvas.drawCircle(c, cell * 0.7, Paint()..color = skin.ludoMedallion);
    canvas.drawCircle(c, cell * 0.35, Paint()..color = skin.ludoMedallionStar);
    canvas.restore();

    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = skin.ludoEdge,
    );
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) =>
      old.skin != skin ||
      old.tableTop != tableTop ||
      old.tableBottom != tableBottom ||
      old.table != table;
}
