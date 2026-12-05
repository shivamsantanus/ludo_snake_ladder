import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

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
    // Paint order = z-order (later widgets sit on top). The current player's
    // pieces render LAST so a piece that's crossing over — or capturing — one on
    // the same cell sits ABOVE it, instead of the two fanning out to share the
    // cell. A stable tiebreak keeps the rest of the ordering flicker-free.
    final currentColor = widget.game.currentColor;
    final ordered = [
      for (final list in widget.game.tokens.values) ...list,
    ]..sort((a, b) {
        final aCur = a.color == currentColor ? 1 : 0;
        final bCur = b.color == currentColor ? 1 : 0;
        if (aCur != bCur) return aCur - bCur;
        final byColor = a.color.index.compareTo(b.color.index);
        return byColor != 0 ? byColor : a.id.compareTo(b.id);
      });

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          final cell = side / LudoBoard._grid;

          // Exception to plain stacking: on a SAFE shared cell (a star, where
          // pieces can't capture) tokens of DIFFERENT colours legitimately rest
          // together — stacking would hide a player's piece under another's, so
          // there we fan them out (each colour visible). Everywhere else a
          // shared cell is transient or single-colour, so it just stacks.
          final byCell = <String, List<LudoToken>>{};
          for (final t in ordered) {
            final c = _centerFor(t);
            byCell.putIfAbsent('${c.dx},${c.dy}', () => []).add(t);
          }
          final fanOffset = <LudoToken, Offset>{};
          final fannedSize = <LudoToken, double>{};
          byCell.forEach((_, group) {
            final si = group.first.sharedIndex;
            final onSafeCell = si != null && safeCells.contains(si);
            final colours = group.map((t) => t.color).toSet();
            if (onSafeCell && colours.length > 1) {
              // Stable slot order (colour, then id) so fan positions don't jump
              // when the z-order re-sorts on a turn change.
              final slots = [...group]..sort((a, b) {
                  final c = a.color.index.compareTo(b.color.index);
                  return c != 0 ? c : a.id.compareTo(b.id);
                });
              for (var i = 0; i < slots.length; i++) {
                final angle = (2 * math.pi * i) / slots.length - math.pi / 2;
                fanOffset[slots[i]] =
                    Offset(math.cos(angle), math.sin(angle)) * (cell * 0.26);
                fannedSize[slots[i]] = cell * 0.46;
              }
            }
          });

          // Default: a token nearly fills its cell; tokens sharing a (non-safe)
          // cell simply stack, top one covering the rest.
          const defaultDisc = 0.72;
          final tokenWidgets = <Widget>[];
          for (final token in ordered) {
            final c = _centerFor(token);
            final off = fanOffset[token] ?? Offset.zero;
            final centerX = c.dx * cell + off.dx;
            final centerY = c.dy * cell + off.dy;
            final discSize = fannedSize[token] ?? cell * defaultDisc;

            final movable = widget.game.movableTokens.contains(token);
            // The disc stays the SAME size whether or not a token is movable
            // (no shrink-on-6). A movable token just reserves a margin of extra
            // space around the disc so its rotating "ready" border can sit
            // *outside* the disc rather than on top of it.
            final boxSize = movable ? discSize * 1.34 : discSize;
            // Keyed + AnimatedPositioned so a token glides to its new cell when
            // the model moves it, instead of snapping there. The model advances
            // `steps` one cell at a time per move (see LudoGame._moveToken), so
            // this only ever animates a single hop; the duration is kept shorter
            // than that per-hop pause so each hop settles before the next
            // begins. It also animates the box grow/shrink as a token gains or
            // loses the ready border, or joins/leaves a safe-cell fan.
            tokenWidgets.add(AnimatedPositioned(
              key: ValueKey('${token.color.name}-${token.id}'),
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              left: centerX - boxSize / 2,
              top: centerY - boxSize / 2,
              width: boxSize,
              height: boxSize,
              child: _TokenPiece(
                token: token,
                movable: movable,
                discSize: discSize,
                steps: token.steps,
                onTap: movable ? () => widget.onTokenTap(token) : null,
              ),
            ));
          }

          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              children: [
                // Isolate the static board in its own layer, same fix as the
                // Snake & Ladder board: without it the CustomPaint layer is
                // shared with the AnimatedPositioned tokens, and a moved
                // token's old cell isn't cleared — leaving a bare number
                // "ghost" behind.
                RepaintBoundary(
                  child: AnimatedBuilder(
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

/// A single token piece: a glossy 3D-looking disc with a white star centred in
/// the middle (pieces are unnumbered, like real Ludo tokens).
///
/// A token that is **ready to move this turn** (the current player has rolled
/// and this piece can legally play the roll) gets a dashed ring that spins
/// around it, sitting *outside* the disc as a border — so the player can see at
/// a glance which pieces they may tap. It fades + grows in when the token
/// becomes movable ("it arrives"), then rotates continuously until the choice
/// is made. A resting / non-movable token is just the plain disc, no border.
///
/// [discSize] is the diameter of the coloured disc itself; the widget's box may
/// be larger (the board reserves a margin for the spinning border on movable
/// tokens), so the disc is always centred and the border is drawn in that
/// margin — the disc never shrinks when a token becomes movable.
///
/// Every piece sits on a soft contact shadow (a radial-gradient ellipse, NOT a
/// blurred `BoxShadow`, so it can't raster-cache and strand as a ghost) for a
/// little depth. Each forward cell-hop (detected via a change in [steps]) also
/// lifts the disc in a small arc while the shadow shrinks beneath it, so a move
/// reads as the piece physically hopping from cell to cell.
class _TokenPiece extends StatefulWidget {
  final LudoToken token;
  final bool movable;
  final double discSize;

  /// The token's current `steps`; a forward change triggers the hop arc.
  final int steps;
  final VoidCallback? onTap;

  const _TokenPiece({
    required this.token,
    required this.movable,
    required this.discSize,
    required this.steps,
    this.onTap,
  });

  @override
  State<_TokenPiece> createState() => _TokenPieceState();
}

class _TokenPieceState extends State<_TokenPiece>
    with TickerProviderStateMixin {
  // One slow revolution of the ready border.
  late final AnimationController _spin;
  // The border's "arrival": fade + grow in over a beat when it appears.
  late final AnimationController _enter;
  // A single up-and-down arc, played once per forward cell-hop.
  late final AnimationController _hop;

  @override
  void initState() {
    super.initState();
    // Created eagerly (not lazily) so dispose() never triggers their first
    // access — instantiating a controller during teardown looks up a
    // deactivated ancestor and throws.
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    // Roughly the board's per-hop glide, so the arc peaks mid-hop and lands as
    // the piece arrives at the next cell.
    _hop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    if (widget.movable) {
      _spin.repeat();
      _enter.value = 1; // already-movable on first build: no entrance flourish
    }
  }

  @override
  void didUpdateWidget(covariant _TokenPiece old) {
    super.didUpdateWidget(old);
    if (widget.movable && !old.movable) {
      _spin.repeat();
      _enter.forward(from: 0); // just became ready → the border arrives
    } else if (!widget.movable && old.movable) {
      _spin.stop();
      _spin.value = 0;
      _enter.value = 0;
    }
    // A forward hop (steps went up by one) → arc up and back down. Retreats
    // (capture, steps decreasing) zip back fast and are left unarced.
    if (widget.steps > old.steps) {
      _hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _enter.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final token = widget.token;
    final discSize = widget.discSize;
    final base = token.color.color;
    final highlight = Color.lerp(base, Colors.white, 0.55)!;
    final shade = Color.lerp(base, Colors.black, 0.28)!;

    // The glossy disc + a centred white star (tokens are unnumbered, like real
    // Ludo pieces), at a fixed size. Built once and reused every animation frame
    // so the rotating border never rebuilds it.
    final disc = SizedBox(
      width: discSize,
      height: discSize,
      child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.35, -0.4),
            radius: 0.95,
            colors: [highlight, base, shade],
            stops: const [0.0, 0.55, 1.0],
          ),
          shape: BoxShape.circle,
          // No blurred BoxShadow here: a blurred sublayer on a widget that
          // glides via AnimatedPositioned can get raster-cached and stranded,
          // leaving a fuzzy grey "ghost" at the token's old cell.
        ),
        alignment: Alignment.center,
        // A plain (unblurred) white star — no shadow, same ghost reason.
        child: Icon(
          Icons.star_rounded,
          color: Colors.white,
          size: discSize * 0.62,
        ),
      ),
    );

    // The piece: the disc, plus (when ready) the spinning dashed border painted
    // in the box's margin around it.
    Widget piece = disc;
    if (widget.movable) {
      final ringColor = Color.lerp(base, Colors.black, 0.35)!;
      piece = AnimatedBuilder(
        animation: Listenable.merge([_spin, _enter]),
        builder: (context, child) {
          final enter = Curves.easeOut.transform(_enter.value);
          return CustomPaint(
            // Solid stroke arcs (no blur / maskFilter), so this never
            // raster-caches and strands like the old blurred shadow did while a
            // token glides via AnimatedPositioned.
            foregroundPainter: _ReadyBorderPainter(
              color: ringColor.withValues(alpha: enter),
              discSize: discSize,
              strokeWidth: discSize * 0.09,
              rotation: _spin.value * 2 * math.pi,
              scaleIn: 0.85 + 0.15 * enter,
            ),
            child: child,
          );
        },
        child: Center(child: disc),
      );
    }

    // Contact shadow + hop arc, wrapping the piece. The shadow is a soft
    // radial-gradient ellipse (no blur filter → ghost-safe) sitting just under
    // the disc; during a hop the disc lifts and the shadow shrinks/fades.
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _hop,
        builder: (context, child) {
          final h = math.sin(math.pi * _hop.value); // 0 → 1 → 0 over the hop
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Transform.translate(
                offset: Offset(0, discSize * 0.44),
                child: Opacity(
                  opacity: 1 - 0.5 * h,
                  child: Transform.scale(
                    scaleX: 1 - 0.28 * h,
                    scaleY: 1 - 0.5 * h,
                    child: SizedBox(
                      width: discSize * 0.9,
                      height: discSize * 0.34,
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
                offset: Offset(0, -discSize * 0.34 * h),
                child: child,
              ),
            ],
          );
        },
        child: piece,
      ),
    );
  }
}

/// Paints a dashed circular border just *outside* the token disc — a ring of
/// arc segments in [color] whose whole pattern is offset by [rotation] radians,
/// so the caller can spin it. The disc is [discSize] across and centred in the
/// (larger) paint box; the border is drawn in the margin around it. Solid
/// stroke arcs only (no blur), so it's safe on a widget that glides via
/// AnimatedPositioned (see the ghost note on [_TokenPiece]).
class _ReadyBorderPainter extends CustomPainter {
  final Color color;
  final double discSize;
  final double strokeWidth;
  final double rotation;

  /// 0..1 entrance scale — the border eases outward from the disc as it arrives.
  final double scaleIn;

  /// Number of dashes around the border.
  static const int _dashes = 9;

  _ReadyBorderPainter({
    required this.color,
    required this.discSize,
    required this.strokeWidth,
    this.rotation = 0,
    this.scaleIn = 1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    // Sit the border just outside the disc edge, easing outward as it arrives.
    final gap = strokeWidth * 0.9;
    final ringRadius = (discSize / 2 + gap + strokeWidth / 2) * scaleIn;
    final rect = Rect.fromCircle(center: center, radius: ringRadius);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    const seg = 2 * math.pi / _dashes;
    const dash = seg * 0.55; // 55% dash, 45% gap
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(rect, i * seg + rotation, dash, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ReadyBorderPainter old) =>
      old.color != color ||
      old.discSize != discSize ||
      old.strokeWidth != strokeWidth ||
      old.rotation != rotation ||
      old.scaleIn != scaleIn;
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
            style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.bold),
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
