import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../cosmetics/board_look.dart';
import '../../cosmetics/move_effects.dart';
import '../../cosmetics/token_piece.dart';
import '../../theme/board_skin.dart';
import '../../theme/board_surface.dart';
import '../../widgets/still_paint.dart';
import 'ludo_game.dart';
import 'ludo_medal.dart';
import 'ludo_models.dart';
import 'ludo_view.dart';

/// A classic cross-shaped Ludo board on a 15x15 grid.
///
/// Tokens are positioned from their model state:
/// * [LudoToken.isInYard] -> one of four slots in the color's corner yard,
/// * [LudoToken.sharedIndex] -> a cell on the 52-cell shared loop,
/// * [LudoToken.homeStretchIndex] -> the color's private run-in lane,
/// * [LudoToken.isHome] -> its slot on an arc in its colour's centre
///   triangle, in the order its colour's tokens got home (F16).
///
/// Tokens sharing a cell fan out so every one shows (F16): 2 side by side, 3
/// in a triangle, 4 in a square, smaller discs. A finished colour's yard
/// shows its place medal instead of empty slots; the medal pops in with a
/// celebration when the colour finishes.
///
/// The shared-path coordinate list is arranged so that indices 0/13/26/39
/// (the values of [LudoColorX.startIndex]) fall on each color's start cell,
/// keeping the geometry in lock-step with the game model.
///
/// Pass [activeColor] to ring that color's yard in a thick, gently pulsing
/// band of its own colour, signalling whose turn it is. Player names are not
/// drawn on the board; the Ludo screen's player cards carry them.
///
/// The board lies on its theme's [BoardSurface] (F22), whose frame is drawn
/// just outside the board's own square. A capture plays the theme's
/// [MoveEffects].
class LudoBoard extends StatefulWidget {
  final LudoGame game;
  final void Function(LudoToken token) onTokenTap;
  final LudoColor? activeColor;

  /// How this device shows the seats (F18): the colour each is painted in,
  /// and the board's turn. The geometry below is the unturned board; every
  /// point goes through [LudoView.turn] on its way to the screen.
  final LudoView view;

  const LudoBoard({
    super.key,
    required this.game,
    required this.onTokenTap,
    this.activeColor,
    this.view = LudoView.standard,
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
    [8, 14], [8, 13], [8, 12], [8, 11], [8, 10],
    [8, 9], // 25-30 (yellow start at 26)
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
      [7, 1],
      [7, 2],
      [7, 3],
      [7, 4],
      [7, 5],
      [7, 6],
    ],
    LudoColor.green: [
      [1, 7],
      [2, 7],
      [3, 7],
      [4, 7],
      [5, 7],
      [6, 7],
    ],
    LudoColor.yellow: [
      [7, 13],
      [7, 12],
      [7, 11],
      [7, 10],
      [7, 9],
      [7, 8],
    ],
    LudoColor.blue: [
      [13, 7],
      [12, 7],
      [11, 7],
      [10, 7],
      [9, 7],
      [8, 7],
    ],
  };

  /// Center (in grid-cell units, so multiply by cell size) of each color's four
  /// token slots. These are centred inside the yard's 4x4 white box — the box
  /// spans cols/rows `col0+1..col0+4` (centre `col0+3`), so the 2x2 cluster
  /// sits at `col0+2` and `col0+4`, symmetric about that centre.
  static const Map<LudoColor, List<Offset>> _yardSlotCenters = {
    LudoColor.red: [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)],
    LudoColor.green: [
      Offset(11, 2),
      Offset(13, 2),
      Offset(11, 4),
      Offset(13, 4)
    ],
    LudoColor.yellow: [
      Offset(11, 11),
      Offset(13, 11),
      Offset(11, 13),
      Offset(13, 13)
    ],
    LudoColor.blue: [
      Offset(2, 11),
      Offset(4, 11),
      Offset(2, 13),
      Offset(4, 13)
    ],
  };

  @override
  State<LudoBoard> createState() => _LudoBoardState();
}

class _LudoBoardState extends State<LudoBoard> with TickerProviderStateMixin {
  /// Breathes the active yard's colour ring (thickness + outer halo). Slow and
  /// gentle: it marks the turn, it shouldn't flash.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// The theme's small effects where a token is captured (F22).
  late final MoveFx _fx;

  /// A token was knocked out on the square centred on [hit] and goes home to
  /// [home] over [time].
  void _onKnock(
      MoveEffects look, Color color, Offset hit, Offset home, Duration time) {
    _fx.hit(look, hit, color);
    // A token that doesn't fly home makes a second, matching entrance there.
    final wait = switch (look.knock) {
      KnockMotion.fly => null,
      KnockMotion.sink => _TokenMoverState._surfaces,
      KnockMotion.flicker => _TokenMoverState._flickersIn,
    };
    if (wait != null) _fx.hit(look, home, color, after: time * wait);
  }

  /// The medal pop + celebration for a colour that just finished (F16).
  late final AnimationController _award = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..value = 1;

  /// The colour whose medal is popping in; null when none is.
  LudoColor? _awardColor;

  /// How many players had finished at the last build, to spot a new finish.
  /// Starts at the restored count, so a restored game doesn't celebrate.
  late int _finishedSeen = widget.game.finishOrder.length;

  @override
  void initState() {
    super.initState();
    _fx = MoveFx(this);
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
    _award.dispose();
    _fx.dispose();
    super.dispose();
  }

  /// Red's four home slots as offsets (cells) from the board centre: an arc
  /// round the medallion inside red's (left) triangle. Other colours turn
  /// these to their side ([_turn]).
  static final List<Offset> _homeArc = [
    for (final deg in const [-31.5, -10.5, 10.5, 31.5])
      Offset(-math.cos(deg * math.pi / 180), math.sin(deg * math.pi / 180)) *
          1.05,
  ];

  /// Diameter (cells) of a finished token on its home arc.
  static const double _homeDisc = 0.32;

  /// Turns an offset from red's side (left) of the centre to [c]'s side.
  static Offset _turn(LudoColor c, Offset o) => switch (c) {
        LudoColor.red => o,
        LudoColor.green => Offset(-o.dy, o.dx), // top
        LudoColor.yellow => Offset(-o.dx, -o.dy), // right
        LudoColor.blue => Offset(o.dy, -o.dx), // bottom
      };

  /// Offsets (cells) from a cell's centre for [n] tokens sharing it, and
  /// their disc size: 2 side by side, 3 a triangle, 4 a square; more (rare:
  /// a crowded star) a ring of smaller discs.
  static (List<Offset>, double) _fan(int n) {
    const s = 0.23;
    return switch (n) {
      2 => (const [Offset(-s, 0), Offset(s, 0)], 0.46),
      3 => (const [Offset(0, -0.22), Offset(-s, 0.18), Offset(s, 0.18)], 0.46),
      4 => (
          const [Offset(-s, -s), Offset(s, -s), Offset(-s, s), Offset(s, s)],
          0.46
        ),
      _ => (
          [
            for (var i = 0; i < n; i++)
              Offset(math.cos(2 * math.pi * i / n - math.pi / 2),
                      math.sin(2 * math.pi * i / n - math.pi / 2)) *
                  0.3
          ],
          0.34
        ),
    };
  }

  /// Center (in grid-cell units) a token currently occupies on screen.
  Offset _centerFor(LudoToken token) => widget.view.turn(_cellFor(token));

  /// Center (in grid-cell units) of [token]'s place on the unturned board.
  Offset _cellFor(LudoToken token) {
    if (token.isHome) {
      final slot = (widget.game.homeSlot(token) ?? 0).clamp(0, 3);
      return const Offset(7.5, 7.5) + _turn(token.color, _homeArc[slot]);
    }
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
    // A seat that left an online match (F15) has no pieces on the board.
    final ordered = [
      for (final e in widget.game.tokens.entries)
        if (!widget.game.hasLeft(e.key)) ...e.value,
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

          // Every cell holding 2+ tokens fans them out (F16), same colour
          // too, so no token hides under another. Home tokens have their own
          // slots, so they never share.
          final byCell = <String, List<LudoToken>>{};
          for (final t in ordered) {
            if (t.isHome) continue;
            final c = _centerFor(t);
            byCell.putIfAbsent('${c.dx},${c.dy}', () => []).add(t);
          }
          final fanOffset = <LudoToken, Offset>{};
          final fannedSize = <LudoToken, double>{};
          byCell.forEach((_, group) {
            if (group.length < 2) return;
            // Stable slot order (colour, then id) so fan positions don't jump
            // when the z-order re-sorts on a turn change.
            final slots = [...group]..sort((a, b) {
                final c = a.color.index.compareTo(b.color.index);
                return c != 0 ? c : a.id.compareTo(b.id);
              });
            final (offsets, disc) = _fan(slots.length);
            for (var i = 0; i < slots.length; i++) {
              fanOffset[slots[i]] = offsets[i] * cell;
              fannedSize[slots[i]] = cell * disc;
            }
          });
          for (final t in ordered) {
            if (t.isHome) fannedSize[t] = cell * _homeDisc;
          }

          // Default: a token alone nearly fills its cell.
          const defaultDisc = 0.72;
          final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
          final game = widget.game;
          final effects = context.boardLook.effects;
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
            // A fanned token's highlight margin overlaps its neighbours, so
            // only its disc (plus a hair) takes a tap there.
            final fanned = fanOffset.containsKey(token);
            // Keyed so each token keeps its own motion: the model advances
            // `steps` one cell at a time (see LudoGame._moveToken), and
            // [_TokenMover] animates each change over the engine's matching
            // delay — a hop, the yard leap, the home leap or a knock-out.
            tokenWidgets.add(_TokenMover(
              key: ValueKey('${token.color.name}-${token.id}'),
              color: widget.view.colorOf(token.color),
              center: center,
              cell: cell,
              boxSize: boxSize,
              discSize: discSize,
              steps: token.steps,
              moving: game.isAnimating,
              timing: still ? _MoveTiming.instant : _MoveTiming.of(game),
              movable: movable,
              tapRadius: fanned ? discSize * 0.55 : null,
              knock: effects.knock,
              onKnock: (hit, home, time) => _onKnock(
                  effects, widget.view.colorOf(token.color), hit, home, time),
              onTap: movable ? () => widget.onTokenTap(token) : null,
            ));
          }

          // Finished colours: a place medal in the yard (F16). A new finish
          // pops its medal in with a celebration (after the home leap's
          // burst); a restored game shows them at rest.
          final finished = game.finishOrder;
          if (finished.length > _finishedSeen) {
            _awardColor = game.playerColors[finished.last];
            // No pop when motion is off or the engine snaps (fast-forward of
            // an online catch-up): the medal just appears.
            if (still || game.homeLeapDelay == Duration.zero) {
              _award.value = 1;
            } else {
              _award.forward(from: 0);
            }
          }
          _finishedSeen = finished.length;
          final medals = <LudoColor, int>{
            for (var i = 0; i < finished.length; i++)
              game.playerColors[finished[i]]!: i + 1,
          };

          final skin = context.boardSkin;
          final size = Size.square(side);
          final rim = BoardSurface.rimFor(side);
          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              // A movable token's highlight on the top row (a lifted disc, a
              // pointer) may reach a little past the board's edge; let it.
              clipBehavior: Clip.none,
              children: [
                // The surface and its frame, on a soft drop shadow.
                Positioned(
                  left: -rim,
                  top: -rim,
                  width: side + 2 * rim,
                  height: side + 2 * rim,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(BoardSurface.frameRadius(side)),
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
                StillPaint(
                  size: size,
                  bleed: rim,
                  painter: _SurfacePainter(skin.surface),
                ),
                // Isolate the static board in its own layer, same fix as the
                // Snake & Ladder board: without it the CustomPaint layer is
                // shared with the AnimatedPositioned tokens, and a moved
                // token's old cell isn't cleared — leaving a bare number
                // "ghost" behind.
                RepaintBoundary(
                  child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(BoardSurface.boardRadius),
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, _) => CustomPaint(
                        size: Size(side, side),
                        painter: _BoardPainter(
                          skin: skin,
                          view: widget.view,
                          activeColor: widget.activeColor,
                          pulse: Curves.easeInOut.transform(_pulse.value),
                          finished: medals.keys.toSet(),
                        ),
                      ),
                    ),
                  ),
                ),
                if (skin.surface.hasOver)
                  StillPaint(
                    size: size,
                    painter: _SurfacePainter(skin.surface, over: true),
                  ),
                for (final e in medals.entries)
                  _YardMedal(
                    key: ValueKey('ludo-medal-${e.key.name}'),
                    at: widget.view.turn(_YardMedal.centerOf(e.key)),
                    ribbon: widget.view.colorOf(e.key),
                    place: e.value,
                    cell: cell,
                    award: e.key == _awardColor ? _award : null,
                  ),
                MoveFxLayer(fx: _fx, cell: cell, front: false),
                ...tokenWidgets,
                MoveFxLayer(fx: _fx, cell: cell, front: true),
                // The celebration's sparks and confetti fly over the tokens.
                if (_awardColor case final c? when medals.containsKey(c))
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _award,
                        builder: (context, _) => CustomPaint(
                          painter: _CelebratePainter(
                            at: widget.view.turn(_YardMedal.centerOf(c)),
                            p: _YardMedal.celebration(_award.value),
                            cell: cell,
                          ),
                        ),
                      ),
                    ),
                  ),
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
  /// straight back to its yard slot. Some themes sink it or fade it home
  /// instead ([KnockMotion]), in the same time.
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

  /// Limits the tap to a circle of this radius round the disc (a fanned
  /// token); null = its whole box.
  final double? tapRadius;

  /// How a capture sends it home, and who to tell: the square it was hit on,
  /// its place at home, and how long the trip takes.
  final KnockMotion knock;
  final void Function(Offset hit, Offset home, Duration time) onKnock;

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
    this.tapRadius,
    required this.knock,
    required this.onKnock,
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

  late Offset _from = widget.center;
  late Offset _to = widget.center;

  /// Disc size (pixels) at the start of the current motion: a token fanning
  /// out, or leaping onto its smaller home slot, resizes along the way.
  late double _fromDisc = widget.discSize;
  _Move _kind = _Move.glide;
  _Move _landKind = _Move.glide;
  Offset _landAt = Offset.zero;

  /// Height left over from a hop cut short by the next one, faded out over
  /// the new hop so the disc never drops a few pixels between cells.
  double _carryLift = 0;

  /// Set while a change snaps, so it plays no landing.
  bool _snapping = false;

  static const double _hopLift = 0.18;
  static const double _knockJolt = 120 / 720; // share of the knock-out

  // Shares of the knock-out for the looks that don't fly home: gone under,
  // and back up at home; or faded out, and back in.
  static const double _sunk = 200 / 720, _surfaces = 400 / 720;
  static const double _flickersOut = 80 / 720, _flickersIn = 550 / 720;

  @override
  void didUpdateWidget(covariant _TokenMover old) {
    super.didUpdateWidget(old);
    if (widget.steps == old.steps &&
        widget.center == old.center &&
        widget.discSize == old.discSize) {
      return;
    }
    final kind = _classify(old.steps, widget.steps);
    final duration = widget.timing.of(kind);
    final here = _centerAt(_move.value);
    _fromDisc = _discAt(_move.value, old.discSize);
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
      // The middle of its square, not its place in a fan.
      widget.onKnock(
          Offset(here.dx.floorToDouble() + 0.5, here.dy.floorToDouble() + 0.5),
          _to,
          duration);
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
    super.dispose();
  }

  static double _arc(double u) => 4 * u * (1 - u); // 0 → 1 → 0
  static double _bump(double u) => math.sin(math.pi * u); // 0 → 1 → 0

  /// A landing squash: 0 → peak → 0 as [v] runs 0 → 1.
  static double _squash(double v) =>
      v <= 0 || v >= 1 ? 0 : math.sin(math.pi * v) * (1 - v) * 1.6;

  /// Where the token is (in cells) at motion progress [u].
  Offset _centerAt(double u) {
    return Offset.lerp(_from, _to, _progress(u))!;
  }

  /// How far along its path the token is at motion progress [u].
  double _progress(double u) {
    return switch (_kind) {
      _Move.glide => Curves.easeOut.transform(u),
      _Move.hop => u,
      _Move.enter || _Move.home => Curves.easeInOutSine.transform(u),
      _Move.knock when widget.knock != KnockMotion.fly => u < _sunk ? 0.0 : 1.0,
      _Move.knock => u < _knockJolt
          ? 0.0
          : Curves.easeInOutSine.transform((u - _knockJolt) / (1 - _knockJolt)),
    };
  }

  /// The disc size (pixels) at motion progress [u], from [_fromDisc] to
  /// [to] (the widget's).
  double _discAt(double u, [double? to]) =>
      _fromDisc + ((to ?? widget.discSize) - _fromDisc) * _progress(u);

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
      case _Move.knock when widget.knock == KnockMotion.sink:
        if (u < _surfaces) {
          return TokenPose(
              scale: 1 -
                  0.55 * Curves.easeInOut.transform(math.min(1, u / _sunk)));
        }
        final w = (u - _surfaces) / (1 - _surfaces);
        return TokenPose(
            lift: 1.1 * _bump(w),
            scale: 0.4 + 0.6 * Curves.easeOut.transform(w));
      case _Move.knock when widget.knock == KnockMotion.flicker:
        return TokenPose.rest;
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

  /// How solid the token is: it leaves and comes back when a look doesn't fly
  /// it home.
  double get _opacity {
    final u = _move.value;
    if (_kind != _Move.knock || u >= 1) return 1;
    final (out, back, shown) = switch (widget.knock) {
      KnockMotion.fly => (1.0, 0.0, 0.0),
      KnockMotion.sink => (_sunk, _surfaces, _surfaces + 0.1),
      KnockMotion.flicker => (_flickersOut, _flickersIn, 1.0),
    };
    if (widget.knock == KnockMotion.fly) return 1;
    return u < back
        ? 1 - math.min(1, u / out)
        : math.min(1, (u - back) / (shown - back));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_move, _settle, _land]),
      builder: (context, _) {
        final cell = widget.cell;
        final here = _centerAt(_move.value);
        final c = here * cell;
        final disc = _discAt(_move.value);
        final box = widget.boxSize * disc / widget.discSize;
        final fx = _MoveFx(
          color: widget.color,
          cell: cell,
          landKind: _landKind,
          land: _land.value,
          landAt: (_landAt - here) * cell,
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
                child: Opacity(
                  opacity: _opacity,
                  child: TokenPiece(
                    color: widget.color,
                    movable: widget.movable,
                    discSize: disc,
                    pose: _pose(),
                    onTap: widget.onTap,
                    tapRadius: widget.tapRadius,
                  ),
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
  const _MoveFx({
    required this.color,
    required this.cell,
    required this.landKind,
    required this.land,
    required this.landAt,
  });
}

/// The motion effects: behind the disc the ripple, rings and glow; in front
/// the sparks. (Where a token is hit, the theme's [MoveEffects] play.) Solid
/// fills and gradients only, no blur (see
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

/// The theme's surface and frame under the board, or ([over]) its light over
/// the board's fills.
class _SurfacePainter extends CustomPainter {
  final BoardSurface surface;
  final bool over;
  _SurfacePainter(this.surface, {this.over = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (over) return surface.paintOver(canvas, size);
    surface.paintFrame(canvas, size.width);
    surface.paint(canvas, size);
  }

  @override
  bool shouldRepaint(_SurfacePainter old) =>
      old.surface != surface || old.over != over;
}

/// Paints the static board (everything but the tokens) in the F12 layout:
/// a track with grid lines, solid home lanes deepening toward the centre, solid
/// start squares with an arrow, tinted safe squares with a star, colour yards
/// with an inner box, and a starred centre medallion. Every colour comes from
/// the active [BoardSkin] (classic = the F12 vivid look).
class _BoardPainter extends CustomPainter {
  final BoardSkin skin;
  final LudoView view;
  final LudoColor? activeColor;

  /// 0..1, the active yard ring's breathing (thickness + halo).
  final double pulse;

  /// Colours that have finished: their yards show a medal, not slots.
  final Set<LudoColor> finished;

  _BoardPainter({
    required this.skin,
    this.view = LudoView.standard,
    this.activeColor,
    this.pulse = 0,
    this.finished = const {},
  });

  static const int grid = LudoBoard._grid;

  /// A player's colour as this skin paints it on the board.
  Color _player(LudoColor c) => skin.tonePlayer(view.colorOf(c));

  static Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  /// [c] as one of the board's fills: the surface shows through a little.
  Color _sheer(Color c) => c.withValues(alpha: skin.playerFillOpacity);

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
    Rect rect(List<int> rc) => Rect.fromCenter(
        center: view.turn(Offset(rc[1] + 0.5, rc[0] + 0.5)) * cell,
        width: cell,
        height: cell);
    void fill(List<int> rc, Color color) =>
        canvas.drawRect(rect(rc), Paint()..color = color);

    // The track's cells only: the yards, lanes and start squares are
    // see-through too, and must show the surface, not the track.
    for (var i = 0; i < LudoBoard._sharedPath.length; i++) {
      if (i % 13 != 0) fill(LudoBoard._sharedPath[i], skin.ludoTrack);
    }

    // Home lanes: solid colour, deepening toward the centre. (The last lane
    // cell sits under the centre triangles, so it isn't painted: they are a
    // little see-through.)
    for (final color in LudoColor.values) {
      final lane = LudoBoard._homeStretch[color]!;
      for (var i = 0; i < lane.length - 1; i++) {
        fill(lane[i], _sheer(_deep(_player(color), i / 4 * 0.18)));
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
      fill(rc, _sheer(_player(color)));
      _drawArrow(canvas, rect(rc).center, cell * 0.3,
          view.turnDir(_startDir[color]!), skin.ludoArrow);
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
    // The yard as shown: its centre turned with the board, its box upright.
    final mid = view.turn(Offset(col0 + 3.0, row0 + 3.0)) * cell;
    final outer =
        Rect.fromCenter(center: mid, width: 6 * cell, height: 6 * cell);
    canvas.drawRect(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_sheer(_light(base, 0.08)), _sheer(_deep(base, 0.18))],
        ).createShader(outer),
    );

    final inner = RRect.fromRectAndRadius(
      Rect.fromCenter(center: mid, width: 4 * cell, height: 4 * cell),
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

    // Empty token slots, filled discs so occupied/empty read clearly. A
    // finished colour's yard holds its medal instead (see [_YardMedal]).
    if (finished.contains(color)) return;
    final slotFill = Paint()..color = base.withValues(alpha: 0.14);
    final slotRing = Paint()
      ..color = base.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.08;
    for (final slot in LudoBoard._yardSlotCenters[color]!) {
      final center = view.turn(slot) * cell;
      canvas.drawCircle(center, cell * 0.42, slotFill);
      canvas.drawCircle(center, cell * 0.42, slotRing);
    }
  }

  void _paintCenter(Canvas canvas, double cell) {
    final x0 = 6 * cell, x1 = 9 * cell;
    final y0 = 6 * cell, y1 = 9 * cell;
    final c = Offset(7.5 * cell, 7.5 * cell);

    void tri(Offset a, Offset b, LudoColor color) {
      a = view.turn(a / cell) * cell;
      b = view.turn(b / cell) * cell;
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
            colors: [_sheer(_deep(base, 0.15)), _sheer(base)],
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
      oldDelegate.skin != skin ||
      oldDelegate.view != view ||
      !setEquals(oldDelegate.finished, finished);
}

/// A finished colour's place medal, centred in its yard's inner box (F16).
/// While [award] runs it pops in (after a beat for the home leap's burst);
/// otherwise it rests there for the rest of the match.
class _YardMedal extends StatelessWidget {
  /// The medal's centre on screen (cells).
  final Offset at;

  /// The ribbon's colour: the one this seat is painted in.
  final Color ribbon;
  final int place;
  final double cell;
  final Animation<double>? award;

  const _YardMedal({
    super.key,
    required this.at,
    required this.ribbon,
    required this.place,
    required this.cell,
    this.award,
  });

  /// The yard's inner-box centre on the unturned board (cells).
  static Offset centerOf(LudoColor c) => switch (c) {
        LudoColor.red => const Offset(3, 3),
        LudoColor.green => const Offset(12, 3),
        LudoColor.yellow => const Offset(12, 12),
        LudoColor.blue => const Offset(3, 12),
      };

  /// Share of [award]'s run before the pop: the home leap's burst plays
  /// first (about 0.45 s of 1.9 s).
  static const double _delay = 0.24;

  /// The pop's scale at [award] value [v].
  static double pop(double v) {
    final u = ((v - _delay) / 0.27).clamp(0.0, 1.0);
    return Curves.easeOutBack.transform(u);
  }

  /// The celebration's progress (0 → 1) at [award] value [v]; it starts
  /// with the pop and runs to the end.
  static double celebration(double v) =>
      v >= 1 ? 1 : ((v - _delay) / (1 - _delay)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final size = cell * 3.2;
    final c = at * cell;
    final medal = PlaceMedal(
      place: place,
      size: size,
      ribbon: context.boardSkin.tonePlayer(ribbon),
    );
    final a = award;
    return Positioned(
      left: c.dx - size / 2,
      top: c.dy - size / 2,
      width: size,
      height: size,
      child: IgnorePointer(
        child: a == null
            ? medal
            : AnimatedBuilder(
                animation: a,
                builder: (context, child) =>
                    Transform.scale(scale: pop(a.value), child: child),
                child: medal,
              ),
      ),
    );
  }
}

/// The finish celebration round a yard medal (F16): a gold glow and ring
/// behind, star sparks, and confetti that bursts up and falls. [p] runs
/// 0 → 1; [at] is in cells. Solid fills and gradients only, no blur (see
/// [TokenPiece]).
class _CelebratePainter extends CustomPainter {
  final Offset at;
  final double p;
  final double cell;
  _CelebratePainter({required this.at, required this.p, required this.cell});

  static const Color _gold = Color(0xFFFFC83D);
  static const List<Color> _confetti = [
    Color(0xFFE53935),
    Color(0xFF43A047),
    Color(0xFFFBC02D),
    Color(0xFF1E88E5),
    _gold,
    Colors.white,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0 || p >= 1) return;
    final c = at * cell;
    // Glow and ring.
    final g = math.sin(math.pi * math.min(1, p * 1.6));
    final r = 3.0 * cell;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          _gold.withValues(alpha: 0.6 * g),
          _gold.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final q = math.min(1.0, p / 0.45);
    if (q < 1) {
      final e = Curves.easeOut.transform(q);
      canvas.drawCircle(
        c,
        (1.0 + 2.4 * e) * cell,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.22 * cell * (1 - 0.5 * q)
          ..color = _gold.withValues(alpha: (1 - q) * 0.9),
      );
      // Star sparks.
      final ee = Curves.easeOutCubic.transform(q);
      for (var i = 0; i < 14; i++) {
        final a = 2 * math.pi * i / 14 - math.pi / 2;
        final rr = (0.8 + 2.4 * ee) * (i.isEven ? 1 : 0.78) * cell;
        final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
        final s = 0.2 * cell * (1 - 0.4 * q);
        final path = Path();
        for (var k = 0; k < 8; k++) {
          final kr = k.isEven ? s * 1.6 : s * 0.56;
          final ang = -math.pi / 2 + k * math.pi / 4;
          final pp = pt + Offset(math.cos(ang) * kr, math.sin(ang) * kr);
          k == 0 ? path.moveTo(pp.dx, pp.dy) : path.lineTo(pp.dx, pp.dy);
        }
        canvas.drawPath(
          path..close(),
          Paint()
            ..color = (i.isEven ? _gold : Colors.white)
                .withValues(alpha: (1.6 * (1 - q)).clamp(0.0, 1.0)),
        );
      }
    }
    // Confetti: up and out, then gravity. A fixed seed: the same burst
    // every time, and no flicker between frames.
    final rnd = math.Random(7);
    final t = p * 1.45; // seconds
    for (var i = 0; i < 30; i++) {
      final a = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 2.4;
      final v = (4.5 + rnd.nextDouble() * 4) * cell;
      final spin = (rnd.nextDouble() - 0.5) * 16;
      final pos = c +
          Offset(math.cos(a), math.sin(a)) * (v * t) +
          Offset(0, 7 * cell * t * t);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(spin * t);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: 0.32 * cell,
          height: 0.16 * cell * (0.4 + 0.6 * math.cos(spin * t).abs()),
        ),
        Paint()
          ..color = _confetti[i % _confetti.length]
              .withValues(alpha: (2.5 * (1 - p)).clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebratePainter old) =>
      old.p != p || old.at != at || old.cell != cell;
}
