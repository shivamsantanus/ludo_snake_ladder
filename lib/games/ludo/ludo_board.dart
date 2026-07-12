import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ludo_game.dart';
import 'ludo_models.dart';

/// A classic cross-shaped Ludo board on a 15x15 grid.
///
/// Tokens are positioned from their model state:
/// * [LudoToken.isInYard] -> one of four slots in the color's corner yard,
/// * [LudoToken.sharedIndex] -> a cell on the 52-cell shared loop,
/// * [LudoToken.homeStretchIndex] -> the color's private run-in lane,
/// * [LudoToken.isHome] -> the central home triangle.
///
/// The shared-path coordinate list is arranged so that indices 0/13/26/39
/// (the values of [LudoColorX.startIndex]) fall on each color's start cell,
/// keeping the geometry in lock-step with the game model.
///
/// Pass [activeColor] to make that color's corner yard pulse/blink, signalling
/// whose turn it is without a separate on-screen banner.
class LudoBoard extends StatefulWidget {
  final LudoGame game;
  final void Function(LudoToken token) onTokenTap;
  final LudoColor? activeColor;

  const LudoBoard({
    super.key,
    required this.game,
    required this.onTokenTap,
    this.activeColor,
  });

  static const int _grid = 15;

  /// The 52 shared-loop cells as [row, col], traced clockwise starting at
  /// red's entry cell so list index == the model's `sharedIndex`.
  static const List<List<int>> _sharedPath = [
    [6, 1], [6, 2], [6, 3], [6, 4], [6, 5], // 0-4  (red start at 0)
    [5, 6], [4, 6], [3, 6], [2, 6], [1, 6], // 5-9
    [0, 6], [0, 7], [0, 8], // 10-12
    [1, 8], [2, 8], [3, 8], [4, 8], [5, 8], // 13-17 (green start at 13)
    [6, 9], [6, 10], [6, 11], [6, 12], [6, 13], [6, 14], // 18-23
    [7, 14], // 24
    [8, 14], [8, 13], [8, 12], [8, 11], [8, 10], [8, 9], // 25-30 (yellow start at 26)
    [9, 8], [10, 8], [11, 8], [12, 8], [13, 8], // 31-35
    [14, 8], [14, 7], [14, 6], // 36-38
    [13, 6], [12, 6], [11, 6], [10, 6], [9, 6], // 39-43 (blue start at 39)
    [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0], // 44-49
    [7, 0], [6, 0], // 50-51
  ];

  /// The six home-stretch cells per color, index 0 (just off the loop) to
  /// index 5 (adjacent to center). Matches `LudoToken.homeStretchIndex`.
  static const Map<LudoColor, List<List<int>>> _homeStretch = {
    LudoColor.red: [
      [7, 1], [7, 2], [7, 3], [7, 4], [7, 5], [7, 6],
    ],
    LudoColor.green: [
      [1, 7], [2, 7], [3, 7], [4, 7], [5, 7], [6, 7],
    ],
    LudoColor.yellow: [
      [7, 13], [7, 12], [7, 11], [7, 10], [7, 9], [7, 8],
    ],
    LudoColor.blue: [
      [13, 7], [12, 7], [11, 7], [10, 7], [9, 7], [8, 7],
    ],
  };

  /// Center (in grid-cell units, so multiply by cell size) of each color's four
  /// token slots. These are centred inside the yard's 4x4 white box — the box
  /// spans cols/rows `col0+1..col0+4` (centre `col0+3`), so the 2x2 cluster
  /// sits at `col0+2` and `col0+4`, symmetric about that centre.
  static const Map<LudoColor, List<Offset>> _yardSlotCenters = {
    LudoColor.red: [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)],
    LudoColor.green: [Offset(11, 2), Offset(13, 2), Offset(11, 4), Offset(13, 4)],
    LudoColor.yellow: [Offset(11, 11), Offset(13, 11), Offset(11, 13), Offset(13, 13)],
    LudoColor.blue: [Offset(2, 11), Offset(4, 11), Offset(2, 13), Offset(4, 13)],
  };

  @override
  State<LudoBoard> createState() => _LudoBoardState();
}

class _LudoBoardState extends State<LudoBoard> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    if (widget.activeColor != null) _blink.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant LudoBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeColor != null && !_blink.isAnimating) {
      _blink.repeat(reverse: true);
    } else if (widget.activeColor == null && _blink.isAnimating) {
      _blink.stop();
      _blink.value = 0;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  /// Center (in grid-cell units) a token currently occupies.
  Offset _centerFor(LudoToken token) {
    if (token.isHome) return const Offset(7.5, 7.5);
    final hs = token.homeStretchIndex;
    if (hs != null) {
      final rc = LudoBoard._homeStretch[token.color]![hs];
      return Offset(rc[1] + 0.5, rc[0] + 0.5);
    }
    final si = token.sharedIndex;
    if (si != null) {
      final rc = LudoBoard._sharedPath[si];
      return Offset(rc[1] + 0.5, rc[0] + 0.5);
    }
    return LudoBoard._yardSlotCenters[token.color]![token.id];
  }

  @override
  Widget build(BuildContext context) {
    final allTokens = [
      for (final list in widget.game.tokens.values) ...list,
    ];

    // Group tokens that share a cell so they can be fanned out.
    final byCell = <String, List<LudoToken>>{};
    for (final t in allTokens) {
      final c = _centerFor(t);
      byCell.putIfAbsent('${c.dx},${c.dy}', () => []).add(t);
    }

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          final cell = side / LudoBoard._grid;

          final tokenWidgets = <Widget>[];
          byCell.forEach((_, group) {
            for (var i = 0; i < group.length; i++) {
              final token = group[i];
              final c = _centerFor(token);
              final centerX = c.dx * cell;
              final centerY = c.dy * cell;

              // Fan out overlapping tokens around a small circle.
              var dx = 0.0, dy = 0.0;
              if (group.length > 1) {
                final angle = (2 * math.pi * i) / group.length;
                dx = math.cos(angle) * cell * 0.2;
                dy = math.sin(angle) * cell * 0.2;
              }

              final size = cell * 0.66;
              final movable = widget.game.movableTokens.contains(token);
              // Keyed + AnimatedPositioned so a token glides to its new cell
              // when the model moves it, instead of snapping there.
              tokenWidgets.add(AnimatedPositioned(
                key: ValueKey('${token.color.name}-${token.id}'),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: centerX + dx - size / 2,
                top: centerY + dy - size / 2,
                width: size,
                height: size,
                child: _TokenPiece(
                  token: token,
                  movable: movable,
                  onTap: movable ? () => widget.onTokenTap(token) : null,
                ),
              ));
            }
          });

          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: _blink,
                  builder: (context, _) => CustomPaint(
                    size: Size(side, side),
                    painter: _BoardPainter(
                      activeColor: widget.activeColor,
                      glow: _blink.value,
                      names: {
                        for (final p in widget.game.players)
                          widget.game.playerColors[p.id]!: p.name,
                      },
                    ),
                  ),
                ),
                ...tokenWidgets,
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A single token piece: a glossy 3D-looking disc. Movable tokens pulse with
/// an outer glow so it's obvious which pieces can be tapped this turn.
class _TokenPiece extends StatefulWidget {
  final LudoToken token;
  final bool movable;
  final VoidCallback? onTap;

  const _TokenPiece({required this.token, required this.movable, this.onTap});

  @override
  State<_TokenPiece> createState() => _TokenPieceState();
}

class _TokenPieceState extends State<_TokenPiece> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.movable) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _TokenPiece oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.movable && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.movable && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.token.color.color;
    final highlight = Color.lerp(base, Colors.white, 0.55)!;
    final shade = Color.lerp(base, Colors.black, 0.28)!;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final t = _pulse.value; // 0..1
          return Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.4),
                radius: 0.95,
                colors: [highlight, base, shade],
                stops: const [0.0, 0.55, 1.0],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.movable ? Colors.white : Colors.white70,
                width: widget.movable ? 3 : 2,
              ),
              boxShadow: [
                const BoxShadow(color: Colors.black45, blurRadius: 3, offset: Offset(0, 2)),
                if (widget.movable)
                  BoxShadow(
                    color: base.withValues(alpha: 0.35 + 0.45 * t),
                    blurRadius: 6 + 10 * t,
                    spreadRadius: 1 + 2 * t,
                  ),
              ],
            ),
            child: child,
          );
        },
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Text(
                '${widget.token.id + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 2)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final LudoColor? activeColor;
  final double glow;

  /// Player name to show inside each colour's house (colours with no player
  /// are absent).
  final Map<LudoColor, String> names;

  _BoardPainter({this.activeColor, this.glow = 0, this.names = const {}});

  static const int grid = LudoBoard._grid;

  /// Unit direction each color's token travels when leaving its start cell,
  /// used to point the start-cell arrow the right way.
  static const Map<LudoColor, Offset> _startDir = {
    LudoColor.red: Offset(1, 0), // east
    LudoColor.green: Offset(0, 1), // south
    LudoColor.yellow: Offset(-1, 0), // west
    LudoColor.blue: Offset(0, -1), // north
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / grid;

    // Warm paper background instead of stark white.
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF6F3EA));

    // Corner yards.
    _paintYard(canvas, cell, LudoColor.red, 0, 0);
    _paintYard(canvas, cell, LudoColor.green, 0, 9);
    _paintYard(canvas, cell, LudoColor.yellow, 9, 9);
    _paintYard(canvas, cell, LudoColor.blue, 9, 0);

    final border = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Shared-path cells.
    for (var i = 0; i < LudoBoard._sharedPath.length; i++) {
      final rc = LudoBoard._sharedPath[i];
      _cellRect(canvas, cell, rc[0], rc[1], Colors.white, border);
    }

    // Home-stretch lanes: a gentle gradient deepening toward the center.
    for (final color in LudoColor.values) {
      final lane = LudoBoard._homeStretch[color]!;
      for (var i = 0; i < lane.length; i++) {
        final rc = lane[i];
        final alpha = 0.4 + 0.4 * (i / (lane.length - 1));
        _cellRect(canvas, cell, rc[0], rc[1], color.color.withValues(alpha: alpha), border);
      }
    }

    // Safe (non-start) cells get a star.
    for (final idx in safeCells) {
      if (idx % 13 == 0) continue; // start cells handled below
      final rc = LudoBoard._sharedPath[idx];
      final center = Offset((rc[1] + 0.5) * cell, (rc[0] + 0.5) * cell);
      _drawStar(canvas, center, cell * 0.34, Colors.grey.shade400);
    }

    // Start cells: a color fill with a white directional arrow.
    for (final color in LudoColor.values) {
      final rc = LudoBoard._sharedPath[color.startIndex];
      _cellRect(canvas, cell, rc[0], rc[1], color.color.withValues(alpha: 0.85), border);
      final center = Offset((rc[1] + 0.5) * cell, (rc[0] + 0.5) * cell);
      _drawArrow(canvas, center, cell * 0.3, _startDir[color]!, Colors.white);
    }

    _paintCenter(canvas, cell);
  }

  void _cellRect(Canvas canvas, double cell, int row, int col, Color fill, Paint border) {
    final rect = Rect.fromLTWH(col * cell, row * cell, cell, cell);
    canvas.drawRect(rect, Paint()..color = fill);
    canvas.drawRect(rect, border);
  }

  void _paintYard(Canvas canvas, double cell, LudoColor color, int row0, int col0) {
    final base = color.color;
    final active = color == activeColor;
    // On the active house the whole frame brightens and dims in time with the
    // blink, so it's unmistakable whose turn it is.
    final lift = active ? 0.5 * glow : 0.0;
    final outer = Rect.fromLTWH(col0 * cell, row0 * cell, 6 * cell, 6 * cell);
    final outerRR = RRect.fromRectAndRadius(outer, Radius.circular(cell * 0.4));
    canvas.drawRRect(
      outerRR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(base, Colors.white, 0.25 + lift)!,
            Color.lerp(base, Colors.white, lift)!,
          ],
        ).createShader(outer),
    );

    final inner = Rect.fromLTWH((col0 + 1) * cell, (row0 + 1) * cell, 4 * cell, 4 * cell);
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, Radius.circular(cell * 0.3)),
      Paint()..color = Colors.white,
    );

    // Empty token slots, filled discs so occupied/empty read clearly.
    final slotFill = Paint()..color = base.withValues(alpha: 0.18);
    final slotRing = Paint()
      ..color = base.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final slot in LudoBoard._yardSlotCenters[color]!) {
      final center = Offset(slot.dx * cell, slot.dy * cell);
      canvas.drawCircle(center, cell * 0.33, slotFill);
      canvas.drawCircle(center, cell * 0.33, slotRing);
    }

    // Player name in the clear horizontal band between the top and bottom
    // token slots (the slots sit at rows col0+2 / col0+4, so row col0+3 is free).
    final name = names[color];
    if (name != null && name.isNotEmpty) {
      _drawFittedText(
        canvas,
        name,
        Offset((col0 + 3) * cell, (row0 + 3) * cell),
        cell * 3.4,
        cell * 0.9,
        Color.lerp(base, Colors.black, 0.45)!,
      );
    }

    // Whose-turn cue: a bright accent ring plus a pulsing glow on the active
    // color's yard.
    if (active) {
      // Constant bright inner ring so the active house always stands out.
      canvas.drawRRect(
        RRect.fromRectAndRadius(outer.deflate(cell * 0.12), Radius.circular(cell * 0.32)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.1
          ..color = Colors.white.withValues(alpha: 0.85),
      );
      // Pulsing outer glow that breathes with the blink.
      canvas.drawRRect(
        outerRR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * (0.16 + 0.3 * glow)
          ..color = Colors.white.withValues(alpha: 0.35 + 0.55 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * (0.12 + 0.28 * glow)),
      );
    }
  }

  void _paintCenter(Canvas canvas, double cell) {
    final x0 = 6 * cell, x1 = 9 * cell;
    final y0 = 6 * cell, y1 = 9 * cell;
    final c = Offset(7.5 * cell, 7.5 * cell);

    void tri(Offset a, Offset b, LudoColor color) {
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..close();
      final base = color.color;
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(base, Colors.white, 0.2)!, base],
          ).createShader(Rect.fromLTRB(x0, y0, x1, y1)),
      );
    }

    tri(Offset(x0, y0), Offset(x0, y1), LudoColor.red); // left
    tri(Offset(x0, y0), Offset(x1, y0), LudoColor.green); // top
    tri(Offset(x1, y0), Offset(x1, y1), LudoColor.yellow); // right
    tri(Offset(x0, y1), Offset(x1, y1), LudoColor.blue); // bottom

    // A small white medallion with a star at the very center — the goal.
    canvas.drawCircle(c, cell * 0.55, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      cell * 0.55,
      Paint()
        ..color = Colors.grey.shade400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    _drawStar(canvas, c, cell * 0.4, Colors.amber.shade600);

    final outline = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(Rect.fromLTRB(x0, y0, x1, y1), outline);
  }

  /// Fills a five-pointed star centred on [center] with outer radius [radius].
  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final inner = radius * 0.42;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : inner;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final p = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  /// Draws a filled triangular arrow of half-length [size] centred on
  /// [center] and pointing along the unit vector [dir].
  void _drawArrow(Canvas canvas, Offset center, double size, Offset dir, Color color) {
    final perp = Offset(-dir.dy, dir.dx);
    final tip = center + dir * size;
    final back = center - dir * (size * 0.7);
    final left = back + perp * (size * 0.8);
    final right = back - perp * (size * 0.8);
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(right.dx, right.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  /// Draws [text] centred at [center], shrinking the font so it fits within
  /// [maxWidth] x [maxHeight].
  void _drawFittedText(
      Canvas canvas, String text, Offset center, double maxWidth, double maxHeight, Color color) {
    var fontSize = maxHeight * 0.7;
    TextPainter build() => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
    var tp = build();
    if (tp.width > maxWidth) {
      fontSize *= maxWidth / tp.width;
      tp = build();
    }
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      oldDelegate.glow != glow || oldDelegate.activeColor != activeColor;
}
