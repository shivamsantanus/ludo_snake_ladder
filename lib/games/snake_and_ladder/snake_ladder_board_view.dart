import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/player.dart';
import '../../theme/app_theme.dart';
import 'snake_ladder_board.dart';

/// The 10x10 Snakes & Ladders board: a numbered boustrophedon grid with the
/// snakes and ladders drawn as real graphics on top, and player tokens that
/// glide to their new cell when a move happens.
class SnakeLadderBoardView extends StatelessWidget {
  final Map<String, int> positions;
  final List<Player> players;
  final Map<int, int> snakes;
  final Map<int, int> ladders;

  /// How long a token takes to glide to its new cell. A quick "hop" for a
  /// single-square walk step; the game raises this for a snake/ladder jump so a
  /// long chute visibly slides/climbs longer than a short one.
  final Duration moveDuration;

  const SnakeLadderBoardView({
    super.key,
    required this.positions,
    required this.players,
    required this.snakes,
    required this.ladders,
    this.moveDuration = const Duration(milliseconds: 170),
  });

  /// Local-space centre (in *cell units*) of board cell [number] (1..100),
  /// inverting the screen's boustrophedon numbering (1 at bottom-left, snaking
  /// up so 100 is at top-left).
  static Offset _cellCenter(int number) {
    final n = number - 1;
    final rowFromBottom = n ~/ 10;
    final posInRow = n % 10;
    final gridRow = 9 - rowFromBottom;
    final gridCol = rowFromBottom.isEven ? posInRow : 9 - posInRow;
    return Offset(gridCol + 0.5, gridRow + 0.5);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          final cell = side / 10;

          // Group co-located tokens so they can be fanned out. Off-board
          // players (position 0) wait in the START cell (square 1) so they're
          // visible in the "house" before they roll a 1 to enter.
          final byCell = <int, List<Player>>{};
          for (final p in players) {
            final pos = positions[p.id] ?? 0;
            final cellForToken = pos < 1 ? 1 : pos;
            byCell.putIfAbsent(cellForToken, () => []).add(p);
          }

          // A single-square walk step is a short glide → the token hops in a
          // small arc for each step; a snake/ladder jump is a longer slide →
          // no arc, it just glides along the chute. (Walk hop is ~170ms; the
          // shortest chute slide is ~260ms, so the duration cleanly tells them
          // apart.)
          final hopOnMove = moveDuration <= const Duration(milliseconds: 210);

          final tokens = <Widget>[];
          byCell.forEach((number, group) {
            final base = _cellCenter(number) * cell;
            for (var i = 0; i < group.length; i++) {
              final p = group[i];
              var offset = Offset.zero;
              if (group.length > 1) {
                final angle = (2 * math.pi * i) / group.length;
                offset = Offset(math.cos(angle), math.sin(angle)) * (cell * 0.2);
              }
              final size = cell * 0.6;
              final c = base + offset;
              // The game steps one cell at a time (a brief hop) and stretches
              // [moveDuration] for a snake/ladder jump so the slide/climb time
              // scales with the chute's length.
              tokens.add(AnimatedPositioned(
                key: ValueKey(p.id),
                duration: moveDuration,
                curve: Curves.easeOut,
                left: c.dx - size / 2,
                top: c.dy - size / 2,
                width: size,
                height: size,
                child: _Token(
                  player: p,
                  size: size,
                  position: positions[p.id] ?? 0,
                  hopOnMove: hopOnMove,
                ),
              ));
            }
          });

          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              children: [
                // Isolate the static board in its own layer. Without this the
                // token widgets share the board's (shouldRepaint:false) layer,
                // and a moved token's old cell isn't cleared — leaving a bare
                // number "ghost". The RepaintBoundary makes the token layer
                // repaint fully each frame, erasing the previous position.
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size(side, side),
                    painter: _BoardPainter(snakes, ladders),
                  ),
                ),
                ...tokens,
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A player token: a glossy disc with a white star (players stay distinct by
/// colour, matching the Ludo tokens). It sits on a soft contact shadow (a
/// radial-gradient ellipse — NOT a blurred `BoxShadow`, which on a moving widget
/// gets raster-cached and stranded as a ghost) for depth, and each single-square
/// walk step lifts it in a small arc while the shadow shrinks beneath it, so a
/// move reads as the piece physically hopping. [hopOnMove] is false for a
/// snake/ladder jump, which just slides along the chute without arcing. Matches
/// the Ludo tokens' motion + look.
class _Token extends StatefulWidget {
  final Player player;
  final double size;

  /// The token's board square; a change (with [hopOnMove]) triggers the arc.
  final int position;
  final bool hopOnMove;

  const _Token({
    required this.player,
    required this.size,
    required this.position,
    required this.hopOnMove,
  });

  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  // A single up-and-down arc, played once per walk step.
  late final AnimationController _hop;

  @override
  void initState() {
    super.initState();
    _hop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void didUpdateWidget(covariant _Token old) {
    super.didUpdateWidget(old);
    if (widget.position != old.position && widget.hopOnMove) {
      _hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.player.color;
    final size = widget.size;

    final disc = Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [
            Color.lerp(base, Colors.white, 0.5)!,
            base,
            Color.lerp(base, Colors.black, 0.25)!,
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        shape: BoxShape.circle,
        // A crisp dark ring instead of a blurred drop shadow: blurred sublayers
        // (box shadow / text shadow) on a moving widget get raster-cached and
        // stranded, leaving a fuzzy grey "ghost" digit at the token's old cell.
        border: Border.all(color: Colors.white, width: 2),
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black.withValues(alpha: 0.25), width: 1),
      ),
      alignment: Alignment.center,
      // A white star (matches the Ludo tokens) rather than the seat number.
      child: Icon(
        Icons.star_rounded,
        color: Colors.white,
        size: size * 0.6,
      ),
    );

    return AnimatedBuilder(
      animation: _hop,
      builder: (context, child) {
        final h = math.sin(math.pi * _hop.value); // 0 → 1 → 0 over the hop
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Soft contact shadow (radial gradient, no blur → ghost-safe); it
            // shrinks/fades as the disc lifts.
            Transform.translate(
              offset: Offset(0, size * 0.44),
              child: Opacity(
                opacity: 1 - 0.5 * h,
                child: Transform.scale(
                  scaleX: 1 - 0.28 * h,
                  scaleY: 1 - 0.5 * h,
                  child: SizedBox(
                    width: size * 0.9,
                    height: size * 0.34,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [Color(0x47000000), Color(0x00000000)],
                          stops: [0.1, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, -size * 0.34 * h),
              child: child,
            ),
          ],
        );
      },
      child: disc,
    );
  }
}

class _BoardPainter extends CustomPainter {
  final Map<int, int> snakes;
  final Map<int, int> ladders;

  _BoardPainter(this.snakes, this.ladders);

  static const _cellLight = Color(0xFFFDFBF4);
  static const _cellDark = Color(0xFFEFEADB);
  static const _ladderRail = Color(0xFF8D6E63);
  static const _ladderRung = Color(0xFFBCAAA4);
  static const _snakeColors = [
    Color(0xFF43A047),
    Color(0xFF00897B),
    Color(0xFF8E24AA),
    Color(0xFFF4511E),
    Color(0xFF3949AB),
    Color(0xFFD81B60),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 10;

    // Cell fills + borders + START/FINISH first (the background).
    _paintCellBackgrounds(canvas, cell);

    // Ladders first, snakes on top (a snake crossing a ladder reads correctly).
    final ladderEntries = ladders.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    for (final e in ladderEntries) {
      _drawLadder(canvas, _center(e.key, cell), _center(e.value, cell), cell);
    }

    final snakeEntries = snakes.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    for (var i = 0; i < snakeEntries.length; i++) {
      final e = snakeEntries[i];
      _drawSnake(
        canvas,
        _center(e.key, cell), // head (higher cell)
        _center(e.value, cell), // tail (lower cell)
        cell,
        _snakeColors[i % _snakeColors.length],
      );
    }

    // Cell numbers LAST so they stay legible on top of the snakes/ladders.
    _paintCellNumbers(canvas, cell);
  }

  Offset _center(int number, double cell) => SnakeLadderBoardView._cellCenter(number) * cell;

  void _paintCellBackgrounds(Canvas canvas, double cell) {
    final border = Paint()
      ..color = Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var number = 1; number <= boardSize; number++) {
      final c = SnakeLadderBoardView._cellCenter(number);
      final col = (c.dx - 0.5).round();
      final row = (c.dy - 0.5).round();
      final rect = Rect.fromLTWH(col * cell, row * cell, cell, cell);

      Color fill = (row + col).isEven ? _cellLight : _cellDark;
      if (number == 1) fill = const Color(0xFFCDECCB); // START
      if (number == boardSize) fill = const Color(0xFFFCE7A1); // FINISH
      canvas.drawRect(rect, Paint()..color = fill);
      canvas.drawRect(rect, border);

      if (number == 1) {
        _drawText(canvas, 'START', Offset(rect.left + cell * 0.1, rect.bottom - cell * 0.3),
            cell * 0.13, const Color(0xFF2E7D32), bold: true);
      } else if (number == boardSize) {
        _drawText(canvas, 'FINISH', Offset(rect.left + cell * 0.08, rect.bottom - cell * 0.3),
            cell * 0.13, const Color(0xFF9A7D00), bold: true);
      }
    }
  }

  /// The little cell number in each corner. Painted last (on top of the
  /// snakes/ladders) with a soft light halo so it stays readable over them.
  void _paintCellNumbers(Canvas canvas, double cell) {
    for (var number = 1; number <= boardSize; number++) {
      final c = SnakeLadderBoardView._cellCenter(number);
      final col = (c.dx - 0.5).round();
      final row = (c.dy - 0.5).round();
      final at = Offset(col * cell + cell * 0.08, row * cell + cell * 0.06);
      _drawText(canvas, '$number', at, cell * 0.16, Colors.black87,
          halo: true);
    }
  }

  void _drawText(Canvas canvas, String text, Offset at, double fontSize, Color color,
      {bool bold = false, bool halo = false}) {
    final weight = bold ? FontWeight.bold : FontWeight.w500;
    // Optional white outline so the text stays readable over snakes/ladders.
    if (halo) {
      final stroke = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            fontSize: fontSize,
            fontWeight: weight,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * 0.35
              ..color = Colors.white.withValues(alpha: 0.9),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      stroke.paint(canvas, at);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            color: color,
            fontSize: fontSize,
            fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  void _drawLadder(Canvas canvas, Offset foot, Offset top, double cell) {
    final axis = top - foot;
    final len = axis.distance;
    if (len == 0) return;
    final dir = axis / len;
    final perp = Offset(-dir.dy, dir.dx);
    final gap = cell * 0.24;

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.15)
      ..strokeWidth = cell * 0.07
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final rail = Paint()
      ..color = _ladderRail
      ..strokeWidth = cell * 0.055
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final rung = Paint()
      ..color = _ladderRung
      ..strokeWidth = cell * 0.04
      ..strokeCap = StrokeCap.round;

    final l1a = foot + perp * (gap / 2), l1b = top + perp * (gap / 2);
    final l2a = foot - perp * (gap / 2), l2b = top - perp * (gap / 2);
    final shadowShift = Offset(cell * 0.03, cell * 0.03);
    canvas.drawLine(l1a + shadowShift, l1b + shadowShift, shadow);
    canvas.drawLine(l2a + shadowShift, l2b + shadowShift, shadow);
    canvas.drawLine(l1a, l1b, rail);
    canvas.drawLine(l2a, l2b, rail);

    final rungs = math.max(2, (len / (cell * 0.6)).round());
    for (var i = 1; i < rungs; i++) {
      final t = i / rungs;
      canvas.drawLine(Offset.lerp(l1a, l1b, t)!, Offset.lerp(l2a, l2b, t)!, rung);
    }
  }

  void _drawSnake(Canvas canvas, Offset head, Offset tail, double cell, Color color) {
    final axis = tail - head;
    final len = axis.distance;
    if (len == 0) return;
    final dir = axis / len;
    final perp = Offset(-dir.dy, dir.dx);

    final waves = math.max(1, (len / (cell * 1.7)).round());
    final amp = cell * 0.30;
    const segments = 48;

    final centers = <Offset>[];
    final widths = <double>[];
    for (var i = 0; i <= segments; i++) {
      final t = i / segments;
      // Amplitude eases in from the head and out toward the tail.
      final lateral = amp * math.sin(t * waves * 2 * math.pi) * (0.35 + 0.65 * math.sin(math.pi * t));
      centers.add(head + dir * (len * t) + perp * lateral);
      // Thick head tapering to a fine point at the tail (not a flat "cut" end).
      widths.add(_lerpD(cell * 0.28, cell * 0.015, t));
    }

    // Build the tapered body outline from the two offset edges.
    final left = <Offset>[];
    final right = <Offset>[];
    for (var i = 0; i <= segments; i++) {
      final tangent = i < segments ? centers[i + 1] - centers[i] : centers[i] - centers[i - 1];
      final tl = tangent.distance == 0 ? dir : tangent / tangent.distance;
      final np = Offset(-tl.dy, tl.dx);
      left.add(centers[i] + np * (widths[i] / 2));
      right.add(centers[i] - np * (widths[i] / 2));
    }

    final body = Path()..moveTo(left.first.dx, left.first.dy);
    for (final p in left.skip(1)) {
      body.lineTo(p.dx, p.dy);
    }
    for (final p in right.reversed) {
      body.lineTo(p.dx, p.dy);
    }
    body.close();

    // Fill with a subtle length-wise gradient, plus a darker outline.
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(color, Colors.white, 0.25)!, color],
        ).createShader(Rect.fromPoints(head, tail)),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.03
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(color, Colors.black, 0.35)!,
    );

    // Belly highlight down the centreline. Stops short of the tail so it stays
    // inside the now-tapered body instead of spilling past the fine tip.
    final spineEnd = (segments * 0.78).round();
    final spine = Path()..moveTo(centers.first.dx, centers.first.dy);
    for (var i = 1; i <= spineEnd; i++) {
      spine.lineTo(centers[i].dx, centers[i].dy);
    }
    canvas.drawPath(
      spine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.045
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.28),
    );

    _drawSnakeHead(canvas, head, -dir, perp, cell, color);
  }

  /// Draws the snake head at [head]. [outward] points away from the body (the
  /// direction the snake "faces"); [perp] is the lateral axis.
  void _drawSnakeHead(Canvas canvas, Offset head, Offset outward, Offset perp, double cell, Color color) {
    final r = cell * 0.22;
    final centre = head + outward * (r * 0.2);
    canvas.drawCircle(
      centre,
      r,
      Paint()..color = Color.lerp(color, Colors.black, 0.12)!,
    );
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.03
        ..color = Color.lerp(color, Colors.black, 0.4)!,
    );

    // Eyes.
    final eyeR = r * 0.32;
    for (final s in [1.0, -1.0]) {
      final eye = centre + perp * (r * 0.45 * s) + outward * (r * 0.25);
      canvas.drawCircle(eye, eyeR, Paint()..color = Colors.white);
      canvas.drawCircle(eye, eyeR * 0.5, Paint()..color = Colors.black);
    }

    // Forked tongue flicking outward.
    final tongue = Paint()
      ..color = const Color(0xFFE53935)
      ..strokeWidth = cell * 0.03
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final base = centre + outward * r;
    final mid = base + outward * (r * 0.7);
    canvas.drawLine(base, mid, tongue);
    canvas.drawLine(mid, mid + outward * (r * 0.4) + perp * (r * 0.4), tongue);
    canvas.drawLine(mid, mid + outward * (r * 0.4) - perp * (r * 0.4), tongue);
  }

  double _lerpD(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      // New match → new map instances → repaint. Same match reuses the same
      // maps, so the static board isn't needlessly repainted.
      !identical(oldDelegate.snakes, snakes) ||
      !identical(oldDelegate.ladders, ladders);
}
