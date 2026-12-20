import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/player.dart';
import '../../cosmetics/board_look.dart';
import '../../cosmetics/move_effects.dart';
import '../../cosmetics/snake_styles.dart';
import '../../cosmetics/token_skin.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_skin.dart';
import '../../theme/board_surface.dart';
import '../../widgets/still_paint.dart';
import 'snake_ladder_board.dart';

/// The 10x10 Snakes & Ladders board: a numbered boustrophedon grid with the
/// snakes and ladders drawn as real graphics on top, and the player tokens.
///
/// The board lies on its theme's [BoardSurface] (F22), whose frame is drawn
/// just outside the board's own square, and its snakes and ladders are one of
/// the theme's pairs (F21, [BoardLook.pairFor]).
///
/// Motion (F19, the user's picks). The board works out what a token is doing
/// from how its square changed:
///
///  * one square on: a low **skip** to the next square, [stepDuration] long,
///    so a walk is a run of skips with no rest between them;
///  * from a ladder's foot to its top: the **zip**: a crouch, a shot up the
///    ladder, then a bounce at the top, with the theme's trail and ring;
///  * from a snake's head to its tail: the **swallow**: the token shrinks
///    into the head, a lump travels down the snake's body, and the token pops
///    out of the tail, spinning, with the theme's hit effect;
///  * anything else (a rematch, a restored game, a rejoining device catching
///    up): it is simply there.
///
/// Tokens sharing a square fan out as on the Ludo board: two side by side,
/// three in a triangle, four in a square, each a little smaller so none is
/// hidden. The token named by [movingId] stays out of the fan (full size,
/// square centre to square centre, drawn on top) until it lands.
class SnakeLadderBoardView extends StatefulWidget {
  final Map<String, int> positions;
  final List<Player> players;
  final Map<int, int> snakes;
  final Map<int, int> ladders;

  /// The token on the move (`SnakeLadderGame.movingId`), or null.
  final String? movingId;

  /// One skip to the next square (`SnakeLadderGame.stepDelay`).
  final Duration stepDuration;

  /// The whole ladder zip and snake swallow (`SnakeLadderGame.ladderClimb` /
  /// `snakeSlide`). Zero (a device catching up) makes the jump instant.
  final Duration ladderDuration;
  final Duration snakeDuration;

  const SnakeLadderBoardView({
    super.key,
    required this.positions,
    required this.players,
    required this.snakes,
    required this.ladders,
    this.movingId,
    this.stepDuration = const Duration(milliseconds: 130),
    this.ladderDuration = const Duration(milliseconds: 710),
    this.snakeDuration = const Duration(milliseconds: 1150),
  });

  /// A lone token's width, in cells, and one in a fan's.
  static const double tokenSize = 0.6;
  static const double fannedTokenSize = 0.46;

  /// Where token [index] of [count] sharing a square sits, from the square's
  /// centre, in cells (Ludo's fan, F16).
  static Offset fanOffset(int index, int count) {
    const d = 0.23;
    return switch (count) {
      <= 1 => Offset.zero,
      2 => Offset(index == 0 ? -d : d, 0),
      3 => const [Offset(0, -0.2), Offset(-d, 0.2), Offset(d, 0.2)][index],
      _ => Offset(index.isEven ? -d : d, index % 4 < 2 ? -d : d),
    };
  }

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
  State<SnakeLadderBoardView> createState() => _SnakeLadderBoardViewState();
}

class _SnakeLadderBoardViewState extends State<SnakeLadderBoardView>
    with SingleTickerProviderStateMixin {
  /// The token that moved last: drawn over the others.
  String? _top;

  /// The theme's small effects on a climb and at a snake's tail (F22).
  late final MoveFx _fx;

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _fx = MoveFx(this);
    _top = widget.movingId;
  }

  @override
  void didUpdateWidget(covariant SnakeLadderBoardView old) {
    super.didUpdateWidget(old);
    if (widget.movingId != null) _top = widget.movingId;
  }

  /// The colour the snake with its head on [head] is painted in (as
  /// [_BoardPainter] picks it), for the lump travelling down its body.
  Color _snakeColor(int head, BoardSkin skin, SnakeStyle style) {
    final heads = widget.snakes.keys.toList()..sort();
    final i = math.max(0, heads.indexOf(head));
    return style.bodyColor(skin.snlSnakes[i % skin.snlSnakes.length]);
  }

  @override
  Widget build(BuildContext context) {
    final skin = context.boardSkin;
    final look = context.boardLook;
    final pair = look.pairFor(widget.snakes, widget.ladders);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          final cell = side / 10;
          final rim = BoardSurface.rimFor(side);

          // Group the resting tokens by square so they can be fanned out.
          // Off-board players (position 0) wait in the START cell (square 1)
          // so they're visible in the "house" before they roll a 1 to enter.
          int squareOf(Player p) => math.max(1, widget.positions[p.id] ?? 0);
          final byCell = <int, List<Player>>{};
          for (final p in widget.players) {
            if (p.id == widget.movingId) continue;
            byCell.putIfAbsent(squareOf(p), () => []).add(p);
          }

          // The last mover goes on top of the stack.
          final order = [
            for (final p in widget.players)
              if (p.id != _top) p,
            for (final p in widget.players)
              if (p.id == _top) p,
          ];

          final tokens = <Widget>[];
          for (final p in order) {
            final centre = SnakeLadderBoardView._cellCenter(squareOf(p));
            final group = byCell[squareOf(p)] ?? const <Player>[];
            final i = group.indexOf(p);
            final fanned = i >= 0 && group.length > 1;
            tokens.add(Positioned.fill(
              key: ValueKey(p.id),
              child: _Token(
                player: p,
                position: widget.positions[p.id] ?? 0,
                at: fanned
                    ? centre + SnakeLadderBoardView.fanOffset(i, group.length)
                    : centre,
                size: fanned
                    ? SnakeLadderBoardView.fannedTokenSize
                    : SnakeLadderBoardView.tokenSize,
                cell: cell,
                snakes: widget.snakes,
                ladders: widget.ladders,
                stepDuration: widget.stepDuration,
                ladderDuration: widget.ladderDuration,
                snakeDuration: widget.snakeDuration,
                snakeColor: (head) => _snakeColor(head, skin, pair.snake),
                fx: _fx,
                effects: look.effects,
                still: still,
              ),
            ));
          }

          return SizedBox(
            width: side,
            height: side,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // A soft drop shadow under the frame.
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
                // The static board is its own layer ([StillPaint] has a
                // RepaintBoundary). Without one the token widgets share the
                // board's (shouldRepaint:false) layer, and a moved token's
                // old cell isn't cleared, leaving a bare number "ghost".
                StillPaint(
                  size: Size.square(side),
                  bleed: rim,
                  painter:
                      _BoardPainter(widget.snakes, widget.ladders, skin, pair),
                ),
                MoveFxLayer(fx: _fx, cell: cell, front: false),
                ...tokens,
                MoveFxLayer(fx: _fx, cell: cell, front: true),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// What a token is doing.
enum _Motion { rest, settle, skip, zip, swallow }

/// One token as drawn this frame. Lengths are in cells.
class _Pose {
  final Offset at;
  final double size;
  final double lift;
  final double sx;
  final double sy;
  final double angle;
  const _Pose(this.at, this.size,
      {this.lift = 0, this.sx = 1, this.sy = 1, this.angle = 0});
}

/// An effect drawn under a moving token.
sealed class _Fx {
  const _Fx();
}

/// A ripple in [color] spreading from [at].
class _Ring extends _Fx {
  final Offset at;
  final double p;
  final Color color;
  const _Ring(this.at, this.p, this.color);
}

/// A lump in the snake's body (the swallowed token).
class _Blob extends _Fx {
  final Offset at;
  final double r;
  final Color color;
  const _Blob(this.at, this.r, this.color);
}

double _easeOut(double u) => 1 - (1 - u) * (1 - u);
double _smooth(double u) => u * u * (3 - 2 * u);

/// A player token, drawn in the equipped [TokenStyle] (Classic: a glossy disc
/// with a white star, matching the Ludo tokens) on a soft contact shadow (a
/// radial-gradient ellipse — NOT a blurred `BoxShadow`, which on a moving
/// widget gets raster-cached and stranded as a ghost). It fills the board and
/// places itself, so its moves can leave the straight line between two
/// squares (see [SnakeLadderBoardView] for the moves).
class _Token extends StatefulWidget {
  final Player player;

  /// The token's board square (0 = still in the start house).
  final int position;

  /// Where it rests, and how wide, in cells (its place in a fan, if any).
  final Offset at;
  final double size;

  /// One cell in logical pixels.
  final double cell;
  final Map<int, int> snakes;
  final Map<int, int> ladders;
  final Duration stepDuration;
  final Duration ladderDuration;
  final Duration snakeDuration;
  final Color Function(int head) snakeColor;

  /// Plays [effects] on the board: up a ladder, and at a snake's tail.
  final MoveFx fx;
  final MoveEffects effects;

  /// "Remove animations" is on: every move is instant.
  final bool still;

  const _Token({
    required this.player,
    required this.position,
    required this.at,
    required this.size,
    required this.cell,
    required this.snakes,
    required this.ladders,
    required this.stepDuration,
    required this.ladderDuration,
    required this.snakeDuration,
    required this.snakeColor,
    required this.fx,
    required this.effects,
    required this.still,
  });

  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  late final AnimationController _run;
  _Motion _motion = _Motion.rest;

  /// Where the running move started.
  Offset _fromAt = Offset.zero;
  double _fromSize = 0;

  /// The snake's colour, for the lump of a swallow.
  Color _lump = Colors.transparent;

  /// The snake it is going down.
  SnakeSpine? _spine;

  /// How long a token takes to shuffle into (or out of) a fan.
  static const Duration _settle = Duration(milliseconds: 160);

  // The zip: crouch, flight, landing. The swallow: gulp, lump, pop out.
  static const double _zipCrouch = 110, _zipFlight = 340, _zipLand = 260;
  static const double _gulpIn = 210, _gulpTravel = 640, _gulpOut = 300;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _motion = _Motion.rest);
        }
      });
  }

  @override
  void didUpdateWidget(covariant _Token old) {
    super.didUpdateWidget(old);
    if (widget.position != old.position) {
      final from = old.position, to = widget.position;
      final (motion, time) = to == from + 1
          ? (_Motion.skip, widget.stepDuration)
          : widget.ladders[from] == to
              ? (_Motion.zip, widget.ladderDuration)
              : widget.snakes[from] == to
                  ? (_Motion.swallow, widget.snakeDuration)
                  : (_Motion.rest, Duration.zero);
      final start = SnakeLadderBoardView._cellCenter(math.max(1, from));
      final end = SnakeLadderBoardView._cellCenter(math.max(1, to));
      if (motion == _Motion.swallow) {
        _lump = widget.snakeColor(from);
        _spine = SnakeSpine(start, end);
      }
      // Each move starts where the last one was heading, so a run of skips
      // goes square to square even if a frame came late.
      _start(motion, time, old.at, old.size);
      if (_motion == _Motion.zip) {
        widget.fx.climb(widget.effects, start, end, time);
      } else if (_motion == _Motion.swallow) {
        const out =
            (_gulpIn + _gulpTravel) / (_gulpIn + _gulpTravel + _gulpOut);
        widget.fx
            .hit(widget.effects, end, widget.player.color, after: time * out);
      }
    } else if (widget.at != old.at || widget.size != old.size) {
      // Its place in the square changed (someone arrived or left). A token
      // in mid-move just lands on the new place.
      if (_motion == _Motion.rest) {
        _start(_Motion.settle, _settle, old.at, old.size);
      } else if (_motion == _Motion.settle) {
        // Shuffled again before it got there: carry on from where it is.
        final e = Curves.easeOutCubic.transform(_run.value);
        _start(_Motion.settle, _settle, Offset.lerp(_fromAt, old.at, e)!,
            _fromSize + (old.size - _fromSize) * e);
      }
    }
  }

  void _start(_Motion motion, Duration time, Offset fromAt, double fromSize) {
    if (motion == _Motion.rest || time == Duration.zero || widget.still) {
      _run.stop();
      _motion = _Motion.rest;
      return;
    }
    _motion = motion;
    _fromAt = fromAt;
    _fromSize = fromSize;
    _run
      ..duration = time
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// The token this frame; its effects are added to [fx].
  _Pose _pose(List<_Fx> fx) {
    final u = _run.value;
    final a = _fromAt, b = widget.at;
    switch (_motion) {
      case _Motion.rest:
        return _Pose(b, widget.size);
      case _Motion.settle:
        final e = Curves.easeOutCubic.transform(u);
        return _Pose(
            Offset.lerp(a, b, e)!, _fromSize + (widget.size - _fromSize) * e);
      case _Motion.skip:
        // Ludo's skip (F14): a low hop, squashed at take-off and landing.
        return _Pose(
          Offset.lerp(a, b, u)!,
          _fromSize + (widget.size - _fromSize) * u,
          lift: 0.16 * math.sin(math.pi * u),
          sy: 1 - 0.08 * math.pow(2 * u - 1, 6).toDouble(),
        );
      case _Motion.zip:
        final ms = u * (_zipCrouch + _zipFlight + _zipLand);
        if (ms < _zipCrouch) {
          final p = math.sin(math.pi / 2 * ms / _zipCrouch);
          return _Pose(a, widget.size, sx: 1 + 0.18 * p, sy: 1 - 0.22 * p);
        }
        if (ms < _zipCrouch + _zipFlight) {
          final p = (ms - _zipCrouch) / _zipFlight;
          final e = p < 0.5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2;
          final stretch = math.sin(math.pi * p);
          return _Pose(Offset.lerp(a, b, e)!, widget.size,
              sx: 1 - 0.12 * stretch, sy: 1 + 0.2 * stretch);
        }
        final p = (ms - _zipCrouch - _zipFlight) / _zipLand;
        final wob = math.sin(math.pi * 2 * p) * (1 - p);
        return _Pose(b, widget.size,
            sx: 1 + 0.16 * wob,
            sy: 1 - 0.16 * wob,
            lift: 0.1 * math.sin(math.pi * p) * (1 - p));
      case _Motion.swallow:
        final ms = u * (_gulpIn + _gulpTravel + _gulpOut);
        if (ms < _gulpIn) {
          final p = ms / _gulpIn;
          fx.add(_Ring(a, p, const Color(0xFFE53935)));
          final s = 1 - _smooth(p);
          return _Pose(a, widget.size, sx: s, sy: s);
        }
        if (ms < _gulpIn + _gulpTravel) {
          final p = _smooth((ms - _gulpIn) / _gulpTravel);
          fx.add(_Blob(_spine?.at(p) ?? a, 0.24 - 0.12 * p, _lump));
          return _Pose(b, widget.size, sx: 0, sy: 0);
        }
        final p = (ms - _gulpIn - _gulpTravel) / _gulpOut;
        // Overshoots to 1.2, settles on 1.
        final s = p < 0.5
            ? 1.2 * _easeOut(p * 2)
            : 1.2 - 0.2 * _smooth((p - 0.5) * 2);
        return _Pose(b, widget.size,
            sx: s,
            sy: s,
            angle: 2 * math.pi * (1 - _easeOut(p)),
            lift: 0.2 * math.sin(math.pi * p));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    // The disc is built once at its resting size; a move only transforms it.
    final box = widget.size * cell;
    final disc = context.tokenSkin.style
        .buildDisc(widget.player.color, box, TokenBoard.snakes);

    return AnimatedBuilder(
      animation: _run,
      builder: (context, child) {
        final fx = <_Fx>[];
        final t = _pose(fx);
        final grow = t.size / widget.size;
        final hidden = t.sx <= 0 || t.sy <= 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (fx.isNotEmpty)
              Positioned.fill(
                child: CustomPaint(painter: _FxPainter(fx, cell)),
              ),
            // Contact shadow: stays on the square while the disc lifts.
            if (!hidden)
              Positioned(
                left: (t.at.dx - t.size * 0.45 * t.sx) * cell,
                top: (t.at.dy + t.size * 0.27) * cell,
                width: t.size * 0.9 * cell * t.sx,
                height: t.size * 0.34 * cell,
                child: Opacity(
                  opacity:
                      (1 - 1.6 * t.lift).clamp(0.0, 1.0) * t.sx.clamp(0.0, 1.0),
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
            if (!hidden)
              Positioned(
                left: t.at.dx * cell - box / 2,
                top: (t.at.dy - t.lift) * cell - box / 2,
                width: box,
                height: box,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..rotateZ(t.angle)
                    ..scaleByDouble(t.sx * grow, t.sy * grow, 1, 1),
                  child: child,
                ),
              ),
          ],
        );
      },
      child: disc,
    );
  }
}

/// Paints a moving token's effects ([_Fx]); lengths are in cells.
class _FxPainter extends CustomPainter {
  final List<_Fx> fx;
  final double cell;
  _FxPainter(this.fx, this.cell);

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in fx) {
      switch (f) {
        case _Ring(:final at, :final p, :final color):
          canvas.drawCircle(
            at * cell,
            cell * (0.3 + 0.55 * p),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.08 * (1 - p)
              ..color = color.withValues(alpha: 0.9 * (1 - p)),
          );
        case _Blob(:final at, :final r, :final color):
          canvas.drawCircle(at * cell, r * cell, Paint()..color = color);
          canvas.drawCircle(
            at * cell,
            r * cell,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.03
              ..color = Color.lerp(color, Colors.black, 0.35)!,
          );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) => true;
}

/// Paints the static board: the surface and its frame, cells, ladders, snakes,
/// numbers. Every colour comes from the active [BoardSkin], the snakes' and
/// ladders' design from [pair].
class _BoardPainter extends CustomPainter {
  final Map<int, int> snakes;
  final Map<int, int> ladders;
  final BoardSkin skin;
  final SnakeLadderPair pair;

  _BoardPainter(this.snakes, this.ladders, this.skin, this.pair);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 10;

    skin.surface.paintFrame(canvas, size.width);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(BoardSurface.boardRadius)));
    skin.surface.paint(canvas, size);

    // Cell fills + borders + START/FINISH first (the background).
    _paintCellBackgrounds(canvas, cell);

    canvas.restore();

    // Ladders first, snakes on top (a snake crossing a ladder reads
    // correctly). The styles draw in cells.
    canvas.save();
    canvas.scale(cell);
    Offset centre(int n) => SnakeLadderBoardView._cellCenter(n);
    final ladderEntries = ladders.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final e in ladderEntries) {
      pair.ladder.paint(canvas, centre(e.key), centre(e.value));
    }
    final snakeEntries = snakes.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final (i, e) in snakeEntries.indexed) {
      pair.snake.paint(
        canvas,
        SnakeSpine(centre(e.key), centre(e.value)), // head, tail
        skin.snlSnakes[i % skin.snlSnakes.length],
        i,
      );
    }
    canvas.restore();

    // Cell numbers LAST so they stay legible on top of the snakes/ladders.
    _paintCellNumbers(canvas, cell);
  }

  void _paintCellBackgrounds(Canvas canvas, double cell) {
    final border = Paint()
      ..color = skin.snlCellLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var number = 1; number <= boardSize; number++) {
      final c = SnakeLadderBoardView._cellCenter(number);
      final col = (c.dx - 0.5).round();
      final row = (c.dy - 0.5).round();
      final rect = Rect.fromLTWH(col * cell, row * cell, cell, cell);

      Color fill = (row + col).isEven ? skin.snlCellLight : skin.snlCellDark;
      if (number == 1) fill = skin.snlStartFill;
      if (number == boardSize) fill = skin.snlFinishFill;
      canvas.drawRect(rect, Paint()..color = fill);
      canvas.drawRect(rect, border);

      if (number == 1) {
        _drawText(
            canvas,
            'START',
            Offset(rect.left + cell * 0.1, rect.bottom - cell * 0.3),
            cell * 0.13,
            skin.snlStartText,
            bold: true);
      } else if (number == boardSize) {
        _drawText(
            canvas,
            'FINISH',
            Offset(rect.left + cell * 0.08, rect.bottom - cell * 0.3),
            cell * 0.13,
            skin.snlFinishText,
            bold: true);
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
      _drawText(canvas, '$number', at, cell * 0.16, skin.snlNumber, halo: true);
    }
  }

  void _drawText(
      Canvas canvas, String text, Offset at, double fontSize, Color color,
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
              ..color = skin.snlNumberHalo,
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

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      // New match → new map instances → repaint. Same match reuses the same
      // maps, so the static board isn't needlessly repainted.
      !identical(oldDelegate.snakes, snakes) ||
      !identical(oldDelegate.ladders, ladders) ||
      oldDelegate.skin != skin ||
      oldDelegate.pair != pair;
}
