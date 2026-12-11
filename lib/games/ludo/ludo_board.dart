import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../cosmetics/token_piece.dart';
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
          final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
          final game = widget.game;
          final tokenWidgets = <Widget>[];
          for (final token in ordered) {
            final off = fanOffset[token] ?? Offset.zero;
            final center = _centerFor(token) + off / cell; // in cells
            final discSize = fannedSize[token] ?? cell * defaultDisc;

            final movable = widget.game.movableTokens.contains(token);
            // The disc stays the SAME size whether or not a token is movable
            // (no shrink-on-6). A movable token just reserves a margin of extra
            // space around the disc for its highlight (see [TokenPiece]).
            final boxSize = movable ? discSize * 1.34 : discSize;
            // Keyed so each token keeps its own motion: the model advances
            // `steps` one cell at a time (see LudoGame._moveToken), and
            // [_TokenMover] animates each change over the engine's matching
            // delay — a hop, the yard leap, the home leap or a knock-out.
            tokenWidgets.add(_TokenMover(
              key: ValueKey('${token.color.name}-${token.id}'),
              color: token.color.color,
              center: center,
              cell: cell,
              boxSize: boxSize,
              discSize: discSize,
              steps: token.steps,
              moving: game.isAnimating,
              timing: still ? _MoveTiming.instant : _MoveTiming.of(game),
              movable: movable,
              onTap: movable ? () => widget.onTokenTap(token) : null,
            ));
          }

          const radius = BorderRadius.all(Radius.circular(_radius));
          final skin = context.boardSkin;
          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              // A movable token's highlight on the top row (a lifted disc, a
              // pointer) may reach a little past the board's edge; let it.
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

/// How long each kind of token motion lasts: the engine's own delays, so the
/// board's animation and the engine's waits line up exactly.
class _MoveTiming {
  final Duration hop, enter, home, knock, glide;
  const _MoveTiming(this.hop, this.enter, this.home, this.knock, this.glide);

  factory _MoveTiming.of(LudoGame g) => _MoveTiming(g.stepDelay, g.enterDelay,
      g.homeLeapDelay, g.captureDelay, const Duration(milliseconds: 150));

  /// "Reduce motion": every change snaps.
  static const instant = _MoveTiming(Duration.zero, Duration.zero,
      Duration.zero, Duration.zero, Duration.zero);

  Duration of(_Move m) => switch (m) {
        _Move.hop => hop,
        _Move.enter => enter,
        _Move.home => home,
        _Move.knock => knock,
        _Move.glide => glide,
      };
}

/// The kinds of token motion (F14, picked from the motion demo).
enum _Move {
  /// Anything that isn't a move: a safe-cell fan forming, a restore, a reset.
  /// A short easeOut slide, no arc.
  glide,

  /// One cell of a move ("Skip"): a low hop at constant speed, no rest.
  hop,

  /// Leaving the yard ("Leap"): a high arc onto the start cell, a squash and a
  /// ripple in the token's colour.
  enter,

  /// The last hop into the centre ("Leap + burst"): a bigger leap, then a
  /// gold glow, ring and star sparks.
  home,

  /// Captured ("Knock-out"): a jolt on its cell, then one spinning arc
  /// straight back to its yard slot, with a puff where it was hit.
  knock,
}

/// One token on the board, animating every change of cell itself. Positions
/// are in cells, so a board resize never reads as a move.
class _TokenMover extends StatefulWidget {
  final Color color;
  final Offset center;
  final double cell;
  final double boxSize;
  final double discSize;
  final int steps;

  /// True while the engine is playing a move: only then is a change of
  /// `steps` a hop, leap or knock-out (a reset or a restore just glides).
  final bool moving;
  final _MoveTiming timing;
  final bool movable;
  final VoidCallback? onTap;

  const _TokenMover({
    super.key,
    required this.color,
    required this.center,
    required this.cell,
    required this.boxSize,
    required this.discSize,
    required this.steps,
    required this.moving,
    required this.timing,
    required this.movable,
    this.onTap,
  });

  @override
  State<_TokenMover> createState() => _TokenMoverState();
}

class _TokenMoverState extends State<_TokenMover>
    with TickerProviderStateMixin {
  /// The current motion, 0 → 1 over its duration.
  late final AnimationController _move = AnimationController(vsync: this)
    ..value = 1
    ..addStatusListener(_onMoveStatus);

  /// The landing squash after a hop, leap or knock-out.
  late final AnimationController _settle = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220))
    ..value = 1;

  /// The landing effect (ripple, gold burst, ring) for [_landKind].
  late final AnimationController _land = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600))
    ..value = 1;

  /// The puff where a knocked-out token was hit.
  late final AnimationController _puff = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450))
    ..value = 1;

  late Offset _from = widget.center;
  late Offset _to = widget.center;
  _Move _kind = _Move.glide;
  _Move _landKind = _Move.glide;
  Offset _landAt = Offset.zero;
  Offset _hitAt = Offset.zero;

  /// Height left over from a hop cut short by the next one, faded out over
  /// the new hop so the disc never drops a few pixels between cells.
  double _carryLift = 0;

  /// Set while a change snaps, so it plays no landing.
  bool _snapping = false;

  static const double _hopLift = 0.18;
  static const double _knockJolt = 120 / 720; // share of the knock-out

  @override
  void didUpdateWidget(covariant _TokenMover old) {
    super.didUpdateWidget(old);
    if (widget.steps == old.steps && widget.center == old.center) return;
    final kind = _classify(old.steps, widget.steps);
    final duration = widget.timing.of(kind);
    final here = _centerAt(_move.value);
    _carryLift = _pose().lift;
    _from = here;
    _to = widget.center;
    _kind = kind;
    _settle.value = 1;
    if (duration == Duration.zero) {
      _snapping = true;
      _move.value = 1;
      _snapping = false;
      _carryLift = 0;
      return;
    }
    _move
      ..duration = duration
      ..forward(from: 0);
    if (kind == _Move.knock) {
      _hitAt = here;
      _puff.forward(from: 0);
    }
  }

  _Move _classify(int from, int to) {
    if (!widget.moving) return _Move.glide;
    if (to == from + 1) {
      if (from == 0) return _Move.enter;
      return to == totalStepsToFinish ? _Move.home : _Move.hop;
    }
    if (to == 0 && from > 0) return _Move.knock;
    return _Move.glide;
  }

  void _onMoveStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _snapping) return;
    if (_kind == _Move.glide) return;
    _settle.forward(from: 0);
    if (_kind != _Move.hop) {
      _landKind = _kind;
      _landAt = _to;
      _land.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _settle.dispose();
    _land.dispose();
    _puff.dispose();
    super.dispose();
  }

  static double _arc(double u) => 4 * u * (1 - u); // 0 → 1 → 0
  static double _bump(double u) => math.sin(math.pi * u); // 0 → 1 → 0

  /// A landing squash: 0 → peak → 0 as [v] runs 0 → 1.
  static double _squash(double v) =>
      v <= 0 || v >= 1 ? 0 : math.sin(math.pi * v) * (1 - v) * 1.6;

  /// Where the token is (in cells) at motion progress [u].
  Offset _centerAt(double u) {
    final t = switch (_kind) {
      _Move.glide => Curves.easeOut.transform(u),
      _Move.hop => u,
      _Move.enter || _Move.home => Curves.easeInOutSine.transform(u),
      _Move.knock => u < _knockJolt
          ? 0.0
          : Curves.easeInOutSine.transform((u - _knockJolt) / (1 - _knockJolt)),
    };
    return Offset.lerp(_from, _to, t)!;
  }

  TokenPose _pose() {
    final u = _move.value;
    final carry = _carryLift * (1 - u);
    final settle = _squash(_settle.value);
    if (u >= 1) {
      // Landed: only the squash is left (a full spin ends where it began).
      if (settle == 0) return TokenPose.rest;
      return TokenPose(
          squash: settle *
              switch (_kind) {
                _Move.hop => 0.28,
                _Move.enter || _Move.knock => 0.45,
                _Move.home => 0.4,
                _Move.glide => 0.0,
              });
    }
    switch (_kind) {
      case _Move.glide:
        return carry == 0 ? TokenPose.rest : TokenPose(lift: carry);
      case _Move.hop:
        return TokenPose(
            lift: _hopLift * _arc(u) + carry, squash: 0.28 * settle);
      case _Move.enter:
        return TokenPose(
            lift: 1.5 * _arc(u) + carry,
            scale: 1 + 0.25 * _bump(u),
            squash: 0.45 * settle);
      case _Move.home:
        return TokenPose(
            lift: 0.9 * _arc(u) + carry,
            scale: 1 + 0.2 * _bump(u),
            squash: 0.4 * settle);
      case _Move.knock:
        if (u < _knockJolt) {
          final v = u / _knockJolt;
          return TokenPose(
              lift: carry,
              shake: math.sin(v * math.pi * 3) * (1 - v) * 0.25,
              squash: _bump(v) * 0.7);
        }
        final w = (u - _knockJolt) / (1 - _knockJolt);
        return TokenPose(
            lift: 2.4 * _arc(w),
            scale: 1 + 0.3 * _bump(w),
            turn: 2 * math.pi * Curves.easeOut.transform(w),
            squash: 0.45 * settle);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_move, _settle, _land, _puff]),
      builder: (context, _) {
        final cell = widget.cell;
        final here = _centerAt(_move.value);
        final c = here * cell;
        final box = widget.boxSize;
        final fx = _MoveFx(
          color: widget.color,
          cell: cell,
          landKind: _landKind,
          land: _land.value,
          landAt: (_landAt - here) * cell,
          puff: _puff.value,
          hitAt: (_hitAt - here) * cell,
        );
        return Positioned(
          left: c.dx - box / 2,
          top: c.dy - box / 2,
          width: box,
          height: box,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _MoveFxPainter(fx, front: false)),
                ),
              ),
              Positioned.fill(
                child: TokenPiece(
                  color: widget.color,
                  movable: widget.movable,
                  discSize: widget.discSize,
                  pose: _pose(),
                  onTap: widget.onTap,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _MoveFxPainter(fx, front: true)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What a [_TokenMover] paints round its token this frame. Offsets are in
/// pixels from the token's centre.
class _MoveFx {
  final Color color;
  final double cell;
  final _Move landKind;
  final double land;
  final Offset landAt;
  final double puff;
  final Offset hitAt;
  const _MoveFx({
    required this.color,
    required this.cell,
    required this.landKind,
    required this.land,
    required this.landAt,
    required this.puff,
    required this.hitAt,
  });
}

/// The motion effects: behind the disc the ripple, rings and glow; in front
/// the sparks and the puff. Solid fills and gradients only, no blur (see
/// [TokenPiece]).
class _MoveFxPainter extends CustomPainter {
  final _MoveFx fx;
  final bool front;
  _MoveFxPainter(this.fx, {required this.front});

  static const Color _gold = Color(0xFFFFC83D);

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero);
    // The landing effect, timed in seconds of the 600 ms controller.
    final s = fx.land * 0.6;
    final at = mid + fx.landAt;
    if (fx.land < 1) {
      switch (fx.landKind) {
        case _Move.enter:
          if (!front) _ring(canvas, at, fx.color, 0.3, 1.3, s / 0.5, 0.14);
        case _Move.home:
          final p = s / 0.6;
          if (front) {
            _sparks(canvas, at, p, 10, 1.9, 0.13, const [_gold, Colors.white],
                stars: true);
          } else {
            _glow(canvas, at, _gold, 1.6, 0.7 * math.sin(math.pi * p));
            _ring(canvas, at, _gold, 0.5, 1.9, p, 0.16);
          }
        case _Move.knock:
          if (!front) _ring(canvas, at, fx.color, 0.3, 1.0, s / 0.4, 0.12);
        case _Move.hop:
        case _Move.glide:
          break;
      }
    }
    if (front && fx.puff < 1) {
      _sparks(canvas, mid + fx.hitAt, fx.puff, 7, 1.0, 0.16,
          const [Color(0xFFB0B0B0), Colors.white]);
    }
  }

  void _ring(Canvas canvas, Offset c, Color color, double r0, double r1,
      double p, double width) {
    if (p <= 0 || p >= 1) return;
    final cell = fx.cell;
    final e = Curves.easeOut.transform(p);
    canvas.drawCircle(
      c,
      (r0 + (r1 - r0) * e) * cell,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * cell * (1 - 0.5 * p)
        ..color = color.withValues(alpha: (1 - p) * 0.9),
    );
  }

  void _glow(Canvas canvas, Offset c, Color color, double r, double alpha) {
    if (alpha <= 0) return;
    final radius = r * fx.cell;
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: c, radius: radius)),
    );
  }

  void _sparks(Canvas canvas, Offset c, double p, int count, double r1,
      double dot, List<Color> colors,
      {bool stars = false}) {
    if (p <= 0 || p >= 1) return;
    final cell = fx.cell;
    final e = Curves.easeOutCubic.transform(p);
    for (var i = 0; i < count; i++) {
      final a = 2 * math.pi * i / count - math.pi / 2;
      final r = (0.35 + (r1 - 0.35) * e) * (i.isEven ? 1 : 0.8) * cell;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r;
      final paint = Paint()
        ..color = colors[i % colors.length]
            .withValues(alpha: (1.6 * (1 - p)).clamp(0.0, 1.0));
      final size = dot * cell * (1 - 0.4 * p);
      if (stars) {
        final path = Path();
        for (var k = 0; k < 8; k++) {
          final rr = k.isEven ? size * 1.6 : size * 0.56;
          final ang = -math.pi / 2 + k * math.pi / 4;
          final q = pt + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
          if (k == 0) {
            path.moveTo(q.dx, q.dy);
          } else {
            path.lineTo(q.dx, q.dy);
          }
        }
        canvas.drawPath(path..close(), paint);
      } else {
        canvas.drawCircle(pt, size, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MoveFxPainter old) => true;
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
