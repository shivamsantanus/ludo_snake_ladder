import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/board_skin.dart';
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
/// Pass [activeColor] to ring that color's yard in a thick, gently pulsing
/// band of its own colour, signalling whose turn it is. Player names are not
/// drawn on the board; the Ludo screen's player cards carry them.
///
/// The look is the F12 "clean" frame: vivid colours, rounded corners, a soft
/// shadow and a hairline edge, no wooden border.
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

class _LudoBoardState extends State<LudoBoard>
    with SingleTickerProviderStateMixin {
  /// Breathes the active yard's colour ring (thickness + outer halo). Slow and
  /// gentle: it marks the turn, it shouldn't flash.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// Corner radius of the board's clean frame.
  static const double _radius = 14;

  @override
  void initState() {
    super.initState();
    if (widget.activeColor != null) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant LudoBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeColor != null && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (widget.activeColor == null && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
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
            // space around the disc for its landing ring (see [_TokenPiece]).
            final boxSize = movable ? discSize * 1.34 : discSize;
            // Keyed + AnimatedPositioned so a token glides to its new cell when
            // the model moves it, instead of snapping there. The model advances
            // `steps` one cell at a time per move (see LudoGame._moveToken), so
            // this only ever animates a single hop; the duration is kept shorter
            // than that per-hop pause so each hop settles before the next
            // begins. It also animates the box grow/shrink as a token gains or
            // loses the landing ring, or joins/leaves a safe-cell fan.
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

          const radius = BorderRadius.all(Radius.circular(_radius));
          final skin = context.boardSkin;
          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              // A lifted (movable) token on the top row may rise a little past
              // the board's edge; let it.
              clipBehavior: Clip.none,
              children: [
                // Clean frame: soft drop shadow under the rounded board.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      boxShadow: [
                        BoxShadow(
                          color: skin.ludoShadow,
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                  ),
                ),
                // Isolate the static board in its own layer, same fix as the
                // Snake & Ladder board: without it the CustomPaint layer is
                // shared with the AnimatedPositioned tokens, and a moved
                // token's old cell isn't cleared — leaving a bare number
                // "ghost" behind.
                RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: radius,
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, _) => CustomPaint(
                        size: Size(side, side),
                        painter: _BoardPainter(
                          skin: skin,
                          activeColor: widget.activeColor,
                          pulse: Curves.easeInOut.transform(_pulse.value),
                        ),
                      ),
                    ),
                  ),
                ),
                // Hairline edge, over the paint, under the tokens.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.fromBorderSide(
                          BorderSide(color: skin.ludoEdge),
                        ),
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

/// A single token piece: a glossy 3D-looking disc with a white rim and a white
/// star centred in the middle (pieces are unnumbered, like real Ludo tokens).
///
/// A token that is **ready to move this turn** (the current player has rolled
/// and this piece can legally play the roll) gets the **Lift** highlight: the
/// disc rises off the board and gently bobs above a landing ring in its own
/// colour, so the player can see at a glance which pieces they may tap. It
/// eases up when the token becomes movable and drops back once the choice is
/// made. (The old spinning dashed ring, and the glow / sweep / ping / pointer
/// alternates, are kept for per-theme styles in F2; see the mockups in
/// `tool/screenshots/mockup_ludo_redesign_test.dart`.)
///
/// [discSize] is the diameter of the coloured disc itself; the widget's box may
/// be larger (the board reserves a margin for the landing ring on movable
/// tokens), so the disc is always centred and never shrinks when a token
/// becomes movable.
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
  // The hover's slow up-and-down bob while the token is movable.
  late final AnimationController _bob;
  // The lift itself: eases the disc up (and the landing ring in) when the
  // token becomes movable, and back down when it stops being one.
  late final AnimationController _enter;
  // A single up-and-down arc, played once per forward cell-hop.
  late final AnimationController _hop;

  @override
  void initState() {
    super.initState();
    // Created eagerly (not lazily) so dispose() never triggers their first
    // access — instantiating a controller during teardown looks up a
    // deactivated ancestor and throws.
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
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
      _bob.repeat(reverse: true);
      _enter.value = 1; // already-movable on first build: no rise flourish
    }
  }

  @override
  void didUpdateWidget(covariant _TokenPiece old) {
    super.didUpdateWidget(old);
    if (widget.movable && !old.movable) {
      _bob.repeat(reverse: true);
      _enter.forward(from: 0); // just became ready → it rises
    } else if (!widget.movable && old.movable) {
      _bob.stop();
      _bob.value = 0;
      _enter.value = 0; // chosen (or turn over): settle straight back down
    }
    // A forward hop (steps went up by one) → arc up and back down. Retreats
    // (capture, steps decreasing) zip back fast and are left unarced.
    if (widget.steps > old.steps) {
      _hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bob.dispose();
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
    final shade = Color.lerp(base, Colors.black, 0.3)!;

    // The glossy disc with a white rim + a centred white star, at a fixed
    // size. Built once and reused every animation frame.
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
          border: Border.all(color: Colors.white, width: discSize * 0.06),
          // No blurred BoxShadow here: a blurred sublayer on a widget that
          // glides via AnimatedPositioned can get raster-cached and stranded,
          // leaving a fuzzy grey "ghost" at the token's old cell.
        ),
        alignment: Alignment.center,
        // A plain (unblurred) white star — no shadow, same ghost reason.
        child: Icon(
          Icons.star_rounded,
          color: Colors.white,
          size: discSize * 0.58,
        ),
      ),
    );

    return GestureDetector(
      onTap: widget.onTap,
      // The whole box (landing ring included) takes the tap, not just the
      // lifted disc.
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_hop, _bob, _enter]),
        builder: (context, child) {
          final h = math.sin(math.pi * _hop.value); // 0 → 1 → 0 over the hop
          final enter = Curves.easeOut.transform(_enter.value);
          final bob = Curves.easeInOut.transform(_bob.value);
          // Hover height, in disc sizes: ~0.28 on average, bobbing ±0.04.
          final hover = enter * (0.24 + 0.08 * bob);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (enter > 0)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LandingRingPainter(
                      color: base,
                      discSize: discSize,
                      enter: enter,
                      hover: hover,
                    ),
                  ),
                ),
              // Contact shadow; a hovering token leaves it to the landing
              // ring's own shadow.
              if (enter < 1)
                Transform.translate(
                  offset: Offset(0, discSize * 0.44),
                  child: Opacity(
                    opacity: (1 - 0.5 * h) * (1 - enter),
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
                offset: Offset(0, -discSize * (0.34 * h + hover)),
                child: child,
              ),
            ],
          );
        },
        child: disc,
      ),
    );
  }
}

/// The Lift highlight's ground: an oval landing ring in the token's deep
/// colour, with a soft shadow inside it that tightens as the disc rises.
/// Gradient-filled, never blurred (see the ghost note on [_TokenPiece]).
class _LandingRingPainter extends CustomPainter {
  final Color color;
  final double discSize;

  /// 0..1: how far the highlight has eased in.
  final double enter;

  /// Current hover height, in disc sizes.
  final double hover;

  _LandingRingPainter({
    required this.color,
    required this.discSize,
    required this.enter,
    required this.hover,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.center(Offset.zero) + Offset(0, discSize * 0.275);
    final grow = 0.85 + 0.15 * enter;
    canvas.drawOval(
      Rect.fromCenter(
        center: ground,
        width: discSize * 1.15 * grow,
        height: discSize * 0.42 * grow,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = discSize * 0.07
        ..color = Color.lerp(color, Colors.black, 0.35)!
            .withValues(alpha: 0.8 * enter),
    );
    // Higher hover → smaller, fainter shadow.
    final shadow = Rect.fromCenter(
      center: ground,
      width: discSize * 0.78 * (1.1 - hover),
      height: discSize * 0.26 * (1.1 - hover),
    );
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(0, 0, 0, 0.38 * enter),
            const Color(0x00000000),
          ],
        ).createShader(shadow),
    );
  }

  @override
  bool shouldRepaint(covariant _LandingRingPainter old) =>
      old.color != color ||
      old.discSize != discSize ||
      old.enter != enter ||
      old.hover != hover;
}

/// Paints the static board (everything but the tokens) in the F12 layout:
/// a track with grid lines, solid home lanes deepening toward the centre, solid
/// start squares with an arrow, tinted safe squares with a star, colour yards
/// with an inner box, and a starred centre medallion. Every colour comes from
/// the active [BoardSkin] (classic = the F12 vivid look).
class _BoardPainter extends CustomPainter {
  final BoardSkin skin;
  final LudoColor? activeColor;

  /// 0..1, the active yard ring's breathing (thickness + halo).
  final double pulse;

  _BoardPainter({required this.skin, this.activeColor, this.pulse = 0});

  static const int grid = LudoBoard._grid;

  /// A player's colour as this skin paints it on the board.
  Color _player(LudoColor c) => skin.tonePlayer(c.color);

  static Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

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
    Rect rect(List<int> rc) =>
        Rect.fromLTWH(rc[1] * cell, rc[0] * cell, cell, cell);
    void fill(List<int> rc, Color color) =>
        canvas.drawRect(rect(rc), Paint()..color = color);

    canvas.drawRect(Offset.zero & size, Paint()..color = skin.ludoTrack);

    // Home lanes: solid colour, deepening toward the centre. (The last lane
    // cell sits under the centre triangles, which paint over it.)
    for (final color in LudoColor.values) {
      final lane = LudoBoard._homeStretch[color]!;
      for (var i = 0; i < lane.length; i++) {
        fill(lane[i], _deep(_player(color), math.min(i, 4) / 4 * 0.18));
      }
    }

    // Safe (non-start) squares: a warm tint with a star.
    for (final idx in safeCells) {
      if (idx % 13 == 0) continue; // start cells handled below
      final rc = LudoBoard._sharedPath[idx];
      fill(rc, skin.ludoSafeFill);
      _drawStar(canvas, rect(rc).center, cell * 0.36, skin.ludoSafeStar);
    }

    // Start squares: solid colour with a white directional arrow.
    for (final color in LudoColor.values) {
      final rc = LudoBoard._sharedPath[color.startIndex];
      fill(rc, _player(color));
      _drawArrow(canvas, rect(rc).center, cell * 0.3, _startDir[color]!,
          skin.ludoArrow);
    }

    // Grid lines over the fills: every track and lane cell.
    final line = Paint()
      ..color = skin.ludoLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final rc in LudoBoard._sharedPath) {
      canvas.drawRect(rect(rc), line);
    }
    for (final lane in LudoBoard._homeStretch.values) {
      for (final rc in lane.take(lane.length - 1)) {
        canvas.drawRect(rect(rc), line);
      }
    }

    _paintYard(canvas, cell, LudoColor.red, 0, 0);
    _paintYard(canvas, cell, LudoColor.green, 0, 9);
    _paintYard(canvas, cell, LudoColor.yellow, 9, 9);
    _paintYard(canvas, cell, LudoColor.blue, 9, 0);

    _paintCenter(canvas, cell);
  }

  void _paintYard(
      Canvas canvas, double cell, LudoColor color, int row0, int col0) {
    final base = _player(color);
    final outer = Rect.fromLTWH(col0 * cell, row0 * cell, 6 * cell, 6 * cell);
    canvas.drawRect(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light(base, 0.08), _deep(base, 0.18)],
        ).createShader(outer),
    );

    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH((col0 + 1) * cell, (row0 + 1) * cell, 4 * cell, 4 * cell),
      Radius.circular(cell * 0.45),
    );
    // A crisp offset shadow (no blur) so the white box sits up off the yard.
    canvas.drawRRect(
      inner.shift(Offset(0, cell * 0.08)),
      Paint()..color = _deep(base, 0.4).withValues(alpha: 0.45),
    );
    canvas.drawRRect(inner, Paint()..color = skin.ludoYardBox);

    // Whose turn: a thick ring in the player's own deep colour hugging the
    // inner box, plus a light halo, both breathing gently with [pulse]. No
    // white glow (it vanished on light yards and read as a blink).
    if (color == activeColor) {
      canvas.drawRRect(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * (0.16 + 0.1 * pulse)
          ..color = _deep(base, 0.25),
      );
      canvas.drawRRect(
        inner.inflate(cell * (0.2 + 0.08 * pulse)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.08
          ..color = _light(base, 0.45).withValues(alpha: 0.55 + 0.45 * pulse),
      );
    }

    // Empty token slots, filled discs so occupied/empty read clearly.
    final slotFill = Paint()..color = base.withValues(alpha: 0.14);
    final slotRing = Paint()
      ..color = base.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.08;
    for (final slot in LudoBoard._yardSlotCenters[color]!) {
      final center = Offset(slot.dx * cell, slot.dy * cell);
      canvas.drawCircle(center, cell * 0.42, slotFill);
      canvas.drawCircle(center, cell * 0.42, slotRing);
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
      final base = _player(color);
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [_deep(base, 0.15), base],
            radius: 0.8,
          ).createShader(Rect.fromCircle(center: c, radius: cell * 1.5)),
      );
    }

    tri(Offset(x0, y0), Offset(x0, y1), LudoColor.red); // left
    tri(Offset(x0, y0), Offset(x1, y0), LudoColor.green); // top
    tri(Offset(x1, y0), Offset(x1, y1), LudoColor.yellow); // right
    tri(Offset(x0, y1), Offset(x1, y1), LudoColor.blue); // bottom

    // A white medallion with a gold rim and star at the very centre — the goal.
    canvas.drawCircle(c, cell * 0.62, Paint()..color = skin.ludoMedallion);
    canvas.drawCircle(
      c,
      cell * 0.62,
      Paint()
        ..color = skin.ludoMedallionRing
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.08,
    );
    _drawStar(canvas, c, cell * 0.42, skin.ludoMedallionStar);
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
  void _drawArrow(
      Canvas canvas, Offset center, double size, Offset dir, Color color) {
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

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.skin != skin;
}
