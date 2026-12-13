// Review renders for F19, Snakes & Ladders level with Ludo (PROJECT_PLAN.md).
//
//   flutter test tool/screenshots/mockup_f19_test.dart
//   sh tool/screenshots/make_f19_demos.sh
//
// Mockup only: nothing in lib/ changes. The board is the real
// SnakeLadderBoardView with no players; the tokens, cards and effects are
// drawn over it here.
//
// Q1  Where the player cards go round the 10x10 board (2 / 3 / 4 players):
//       A  corners, as Ludo: a row above and a row below the board
//       B  all below: the board under the ad, cards in a grid beneath it
//       C  chips + turn card: slim chips above, one big card with the die below
// Q2  Tokens sharing a square: today's ring, or Ludo's fan.
// Q3  Motion (playable): the walk, the ladder climb and the snake slide.
//       Now  240 ms steps, straight glides
//       A    skip per cell; climb rung by rung; ride the snake's curves
//       B    skip per cell; zip up the ladder; swallowed, comes out the tail
//
// → screenshots/mockups/f19/{layout_a,layout_b,layout_c,fan}.png and
//   anim/motion/f_000.png … (50 fps), joined by make_f19_demos.sh.
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_medal.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_header.dart';

// ---------------------------------------------------------------------------
// The board with mock tokens and effects over it
// ---------------------------------------------------------------------------

/// Centre of square [number] in cell units (as the board view's own mapping).
Offset _cell(int number) {
  final n = number - 1;
  final rowFromBottom = n ~/ 10;
  final posInRow = n % 10;
  final gridCol = rowFromBottom.isEven ? posInRow : 9 - posInRow;
  return Offset(gridCol + 0.5, (9 - rowFromBottom) + 0.5);
}

/// One token as drawn this frame. Lengths are in cells.
class _Tok {
  final Color color;
  final Offset at;
  final double size;
  final double lift;
  final double sx;
  final double sy;
  final double angle;
  const _Tok(this.color, this.at,
      {this.size = 0.6,
      this.lift = 0,
      this.sx = 1,
      this.sy = 1,
      this.angle = 0});
}

sealed class _Fx {
  const _Fx();
}

/// Gold rays bursting out of [at].
class _Sparks extends _Fx {
  final Offset at;
  final double p;
  const _Sparks(this.at, this.p);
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

/// A fading copy of the token behind a fast move.
class _Ghost extends _Fx {
  final Offset at;
  final double alpha;
  final Color color;
  const _Ghost(this.at, this.alpha, this.color);
}

class _FxPainter extends CustomPainter {
  final List<_Fx> fx;
  final double cell;
  _FxPainter(this.fx, this.cell);

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in fx) {
      switch (f) {
        case _Sparks(:final at, :final p):
          final c = at * cell;
          final paint = Paint()
            ..color = const Color(0xFFFFC107).withValues(alpha: 1 - p)
            ..strokeWidth = cell * 0.07
            ..strokeCap = StrokeCap.round;
          for (var i = 0; i < 8; i++) {
            final a = i * math.pi / 4 + math.pi / 8;
            final d = Offset(math.cos(a), math.sin(a));
            canvas.drawLine(c + d * cell * (0.38 + 0.35 * p),
                c + d * cell * (0.52 + 0.5 * p), paint);
          }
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
        case _Ghost(:final at, :final alpha, :final color):
          canvas.drawCircle(at * cell, cell * 0.26,
              Paint()..color = color.withValues(alpha: alpha));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) => true;
}

class _MockBoard extends StatelessWidget {
  final BoardLayout layout;
  final double side;
  final List<_Tok> tokens;
  final List<_Fx> fx;
  const _MockBoard(
      {required this.layout,
      required this.side,
      required this.tokens,
      this.fx = const []});

  @override
  Widget build(BuildContext context) {
    final cell = side / 10;
    final style = context.tokenSkin.style;
    return SizedBox.square(
      dimension: side,
      child: Stack(clipBehavior: Clip.none, children: [
        SnakeLadderBoardView(
          positions: const {},
          players: const [],
          snakes: layout.snakes,
          ladders: layout.ladders,
        ),
        for (final t in tokens) ...[
          // Contact shadow: stays on the square while the disc lifts.
          Positioned(
            left: (t.at.dx - t.size * 0.45) * cell,
            top: (t.at.dy + t.size * 0.27) * cell,
            width: t.size * 0.9 * cell * t.sx,
            height: t.size * 0.34 * cell,
            child: Opacity(
              opacity: (1 - 1.6 * t.lift).clamp(0.0, 1.0) *
                  t.sx.clamp(0.0, 1.0),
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
          Positioned(
            left: (t.at.dx - t.size / 2) * cell,
            top: (t.at.dy - t.size / 2 - t.lift) * cell,
            width: t.size * cell,
            height: t.size * cell,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..rotateZ(t.angle)
                ..scaleByDouble(t.sx, t.sy, 1, 1),
              child: style.buildDisc(t.color, t.size * cell, TokenBoard.snakes),
            ),
          ),
        ],
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _FxPainter(fx, cell)),
          ),
        ),
      ]),
    );
  }
}

/// Today's placement: every token 0.6 of a cell, on a ring when they share.
List<_Tok> _ringed(Map<int, List<Color>> byCell) => [
      for (final e in byCell.entries)
        for (var i = 0; i < e.value.length; i++)
          _Tok(
            e.value[i],
            _cell(e.key) +
                (e.value.length == 1
                    ? Offset.zero
                    : Offset(math.cos(2 * math.pi * i / e.value.length),
                            math.sin(2 * math.pi * i / e.value.length)) *
                        0.2),
          ),
    ];

/// Ludo's fan (F16): 2 side by side, 3 a triangle, 4 a square, smaller discs.
List<_Tok> _fanned(Map<int, List<Color>> byCell) {
  const two = [Offset(-0.23, 0), Offset(0.23, 0)];
  const three = [Offset(0, -0.2), Offset(-0.23, 0.2), Offset(0.23, 0.2)];
  const four = [
    Offset(-0.23, -0.23),
    Offset(0.23, -0.23),
    Offset(-0.23, 0.23),
    Offset(0.23, 0.23)
  ];
  return [
    for (final e in byCell.entries)
      for (var i = 0; i < e.value.length; i++)
        if (e.value.length == 1)
          _Tok(e.value[i], _cell(e.key))
        else
          _Tok(
            e.value[i],
            _cell(e.key) +
                switch (e.value.length) { 2 => two, 3 => three, _ => four }[i],
            size: 0.46,
          ),
  ];
}

/// A zoomed window on the bottom-left [cols] x [rows] cells of a board.
class _Window extends StatelessWidget {
  final double cell;
  final int cols;
  final int rows;
  final Widget Function(double side) board;
  const _Window(
      {required this.cell,
      required this.cols,
      required this.rows,
      required this.board});

  @override
  Widget build(BuildContext context) => Container(
        width: cols * cell,
        height: rows * cell,
        decoration:
            BoxDecoration(border: Border.all(color: const Color(0xFF999999))),
        child: ClipRect(
          child: Stack(children: [
            Positioned(left: 0, bottom: 0, child: board(cell * 10)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Q1: card placement
// ---------------------------------------------------------------------------

const _names = ['Asha', 'Ben', 'Chitra', 'Dev'];
const _colors = [
  AppColors.playerRed,
  AppColors.playerGreen,
  AppColors.playerAmber,
  AppColors.playerBlue,
];

/// One seat in a layout mock.
class _SeatState {
  final int index;
  final int square; // 0 = still at the start
  final bool isBot;
  final int? place;
  const _SeatState(this.index, this.square, {this.isBot = false, this.place});
  String get name => isBot ? 'Bot ${index + 1}' : _names[index];
  Color get color => _colors[index];
}

class _Scenario {
  final List<_SeatState> seats;
  final int active;
  final int roll;
  const _Scenario(this.seats, this.active, this.roll);

  String get status {
    final s = seats[active];
    if (s.isBot) return 'Thinking…';
    return s.square == 0 ? 'Roll a 1 to start' : 'Your roll';
  }
}

const _two = _Scenario([_SeatState(0, 41), _SeatState(1, 7)], 0, 4);
const _three = _Scenario(
    [_SeatState(0, 23), _SeatState(1, 23, isBot: true), _SeatState(2, 0)],
    1,
    2);
const _four = _Scenario([
  _SeatState(0, 58),
  _SeatState(1, 58),
  _SeatState(2, 100, place: 1),
  _SeatState(3, 86),
], 3, 5);

final BoardLayout _layoutBoard = BoardLayout.random(math.Random(3));

/// The S&L player card: the Ludo card's shape, with the player's square and
/// a progress bar where Ludo has its token slots.
class _SnlCard extends StatelessWidget {
  final _SeatState seat;
  final bool active;
  final bool dieOnRight;
  final double height;
  final String? status;
  final Widget? die;
  final double dieBox;

  /// Idle time left on the active card's edge (1 → 0); null for a bot.
  final double? timer;
  const _SnlCard(
      {required this.seat,
      required this.active,
      required this.dieOnRight,
      required this.height,
      this.status,
      this.die,
      this.dieBox = 60,
      this.timer});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final c = seat.color;
    final rich = height >= LudoPlayerCard.richFrom;
    final avatarSize = rich ? 44.0 : 38.0;
    final place = seat.place;
    final medal = place == null ? null : PlaceMedal.metal(place);
    final align =
        dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end;

    final avatar = place != null
        ? PlaceMedal(place: place, size: avatarSize)
        : Container(
            width: avatarSize,
            height: avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(c, Colors.white, 0.15)!,
                  Color.lerp(c, Colors.black, 0.15)!
                ],
              ),
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: seat.isBot
                ? const Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 20)
                : Text(seat.name[0],
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17)),
          );

    final String line;
    final Color lineColor;
    if (place != null) {
      line = '${PlaceMedal.ordinal(place)} place';
      lineColor = Color.lerp(medal, Colors.black, 0.35)!;
    } else if (active && status != null) {
      line = status!;
      lineColor = Color.lerp(c, Colors.black, 0.3)!;
    } else {
      line = seat.square == 0 ? 'At start' : 'Square ${seat.square}';
      lineColor = palette.inkSoft;
    }

    final info = Expanded(
      child: Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(seat.name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: rich ? 16 : 15,
                  color: palette.ink)),
          SizedBox(height: rich ? 5 : 4),
          Text(line,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: rich ? 12.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: lineColor)),
          if (rich) ...[
            const SizedBox(height: 7),
            // How far up the board: 0–100.
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                width: double.infinity,
                child: Stack(children: [
                  Positioned.fill(
                      child: ColoredBox(color: c.withValues(alpha: 0.18))),
                  FractionallySizedBox(
                    alignment: dieOnRight
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    widthFactor: seat.square / 100,
                    child: ColoredBox(color: c),
                  ),
                ]),
              ),
            ),
          ],
        ],
      ),
    );

    final children = <Widget>[
      avatar,
      const SizedBox(width: 10),
      info,
      if (die != null) ...[
        const SizedBox(width: 6),
        SizedBox(width: dieBox, height: dieBox, child: Center(child: die)),
      ],
    ];

    return CustomPaint(
      foregroundPainter: active ? _EdgePainter(c, timer) : null,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active
              ? Color.lerp(palette.surface, c, 0.14)
              : medal != null
                  ? Color.lerp(palette.surface, medal, 0.12)
                  : palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: active
              ? null
              : medal != null
                  ? Border.all(color: medal, width: 1.5)
                  : Border.all(color: palette.surfaceLine),
          boxShadow: [
            BoxShadow(
              color:
                  active ? c.withValues(alpha: 0.35) : const Color(0x143A342B),
              blurRadius: active ? 16 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Opacity(
          opacity: active || place != null ? 1 : 0.85,
          child:
              Row(children: dieOnRight ? children : children.reversed.toList()),
        ),
      ),
    );
  }
}

/// The active card's border as the idle timer (as `_CardEdgePainter`).
class _EdgePainter extends CustomPainter {
  final Color color;
  final double? left;
  _EdgePainter(this.color, this.left);

  @override
  void paint(Canvas canvas, Size size) {
    const i = 1.25, r = 18.0;
    final w = size.width, h = size.height;
    const corner = Radius.circular(r - i);
    final outline = Path()
      ..moveTo(w / 2, i)
      ..lineTo(w - r, i)
      ..arcToPoint(Offset(w - i, r), radius: corner)
      ..lineTo(w - i, h - r)
      ..arcToPoint(Offset(w - r, h - i), radius: corner)
      ..lineTo(r, h - i)
      ..arcToPoint(Offset(i, h - r), radius: corner)
      ..lineTo(i, r)
      ..arcToPoint(const Offset(r, i), radius: corner)
      ..close();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color;
    final left = this.left;
    if (left == null) {
      canvas.drawPath(outline, paint);
      return;
    }
    canvas.drawPath(outline, paint..color = color.withValues(alpha: 0.22));
    final metric = outline.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * left),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _EdgePainter old) => true;
}

/// Option C's slim chip: a dot, the name and the square.
class _Chip extends StatelessWidget {
  final _SeatState seat;
  final bool active;
  const _Chip(this.seat, this.active);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final c = seat.color;
    final place = seat.place;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: active ? Color.lerp(palette.surface, c, 0.16) : palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: active ? c : palette.surfaceLine, width: active ? 2 : 1),
      ),
      child: Row(children: [
        if (place != null)
          PlaceMedal(place: place, size: 24)
        else
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: seat.isBot
                ? const Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 11)
                : null,
          ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(seat.name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: palette.ink)),
              Text(
                  place != null
                      ? PlaceMedal.ordinal(place)
                      : seat.square == 0
                          ? 'At start'
                          : 'Sq ${seat.square}',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: palette.inkSoft)),
            ],
          ),
        ),
      ]),
    );
  }
}

enum _Layout { corners, below, chips }

class _MockSnl extends StatelessWidget {
  final _Layout layout;
  final _Scenario s;
  const _MockSnl(this.layout, this.s);

  @override
  Widget build(BuildContext context) => SkinChrome(
        child: GameBackdrop(
          child: Builder(
            builder: (context) => Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(children: [
                  GameHeader(title: 'Snakes & Ladders', onHelp: () {}),
                  const BannerAdSlot(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => switch (layout) {
                        _Layout.corners => _corners(box),
                        _Layout.below => _below(box),
                        _Layout.chips => _chips(box),
                      },
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _die(double size) => DiceWidget(
        value: s.roll,
        accent: s.seats[s.active].color,
        onRoll: () {},
        size: size,
        rollStyle: DiceRollStyle.toss,
        showTimerRing: false,
        showHint: false,
      );

  Widget _board(double side) {
    final byCell = <int, List<Color>>{};
    for (final seat in s.seats) {
      byCell.putIfAbsent(math.max(1, seat.square), () => []).add(seat.color);
    }
    return _MockBoard(layout: _layoutBoard, side: side, tokens: _fanned(byCell));
  }

  Widget _card(int? i, double height, bool dieOnRight) {
    if (i == null || i >= s.seats.length) return SizedBox(height: height);
    final active = i == s.active;
    final dieSize = LudoPlayerCard.dieSizeFor(height);
    return _SnlCard(
      seat: s.seats[i],
      active: active,
      dieOnRight: dieOnRight,
      height: height,
      status: active ? s.status : null,
      die: active ? _die(dieSize) : null,
      dieBox: dieSize + 14,
      timer: s.seats[i].isBot ? null : 0.68,
    );
  }

  /// Two cards side by side; the active one takes 3 : 2, and a card alone in
  /// its row keeps the larger share.
  Widget _row(int? left, int? right, double height) {
    bool has(int? i) => i != null && i < s.seats.length;
    int flex(int? me, int? other) =>
        !has(me) ? 2 : (me == s.active || !has(other) ? 3 : 2);
    var lf = flex(left, right), rf = flex(right, left);
    if (has(left) && has(right) && left != s.active && right != s.active) {
      lf = rf = 1;
    }
    return LayoutBuilder(builder: (context, b) {
      final share = (b.maxWidth - 10) * lf / (lf + rf);
      return Row(children: [
        SizedBox(width: share, child: _card(left, height, true)),
        const SizedBox(width: 10),
        Expanded(child: _card(right, height, false)),
      ]);
    });
  }

  // A: as Ludo. Seat 1 bottom-left, then clockwise; 2 players sit diagonally.
  Widget _corners(BoxConstraints box) {
    const gap = 10.0, pad = 6.0;
    final width = math.max(0.0, box.maxWidth - 24);
    final slack = math.max(
        0.0,
        box.maxHeight -
            (width + 2 * LudoPlayerCard.minHeight + 2 * gap + 2 * pad));
    final cardH = (LudoPlayerCard.minHeight + slack / 2)
        .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
        .toDouble();
    final side =
        math.min(width, box.maxHeight - 2 * (cardH + gap) - 2 * pad);
    final n = s.seats.length;
    final topLeft = n == 2 ? null : 1;
    final topRight = n == 2 ? 1 : 2;
    return Center(
      child: SizedBox(
        width: width,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _row(topLeft, topRight, cardH),
          const SizedBox(height: gap),
          _board(side),
          const SizedBox(height: gap),
          _row(0, n == 4 ? 3 : null, cardH),
        ]),
      ),
    );
  }

  // B: the board first, every card under it.
  Widget _below(BoxConstraints box) {
    const gap = 10.0, pad = 6.0;
    final width = math.max(0.0, box.maxWidth - 24);
    final rows = s.seats.length > 2 ? 2 : 1;
    final room = box.maxHeight - width - 2 * pad - gap * rows;
    final cardH = (room / rows)
        .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
        .toDouble();
    final side =
        math.min(width, box.maxHeight - rows * (cardH + gap) - 2 * pad);
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: pad),
        child: SizedBox(
          width: width,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _board(side),
            const SizedBox(height: gap),
            _row(0, 1, cardH),
            if (rows == 2) ...[
              const SizedBox(height: gap),
              _row(2, s.seats.length == 4 ? 3 : null, cardH),
            ],
          ]),
        ),
      ),
    );
  }

  // C: everyone as a chip above; whoever's turn it is gets the card below.
  Widget _chips(BoxConstraints box) {
    const gap = 10.0, pad = 6.0, chipH = 44.0, cardH = 96.0;
    final width = math.max(0.0, box.maxWidth - 24);
    final side =
        math.min(width, box.maxHeight - chipH - cardH - 2 * gap - 2 * pad);
    return Center(
      child: SizedBox(
        width: width,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            for (var i = 0; i < s.seats.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _Chip(s.seats[i], i == s.active)),
            ],
          ]),
          const SizedBox(height: gap),
          _board(side),
          const SizedBox(height: gap),
          _SnlCard(
            seat: s.seats[s.active],
            active: true,
            dieOnRight: true,
            height: cardH,
            status: s.status,
            die: _die(58),
            dieBox: 76,
            timer: s.seats[s.active].isBot ? null : 0.68,
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Q3: motion
// ---------------------------------------------------------------------------

/// Ladder 5 → 26 and snake 43 → 17, both inside the bottom-left 6 x 5 cells.
const _motionLayout = BoardLayout(snakes: {43: 17}, ladders: {5: 26});
const _blue = AppColors.playerBlue;
const _red = AppColors.playerRed;

double _easeOut(double u) => 1 - (1 - u) * (1 - u);
double _smooth(double u) => u * u * (3 - 2 * u);

/// A point [s] (0 head → 1 tail) along the drawn snake's centreline.
Offset _snakeAt(int head, int tail, double s) {
  final a = _cell(head), b = _cell(tail);
  final axis = b - a;
  final len = axis.distance;
  final dir = axis / len;
  final perp = Offset(-dir.dy, dir.dx);
  final waves = math.max(1, (len / 1.7).round());
  final lateral = 0.30 *
      math.sin(s * waves * 2 * math.pi) *
      (0.35 + 0.65 * math.sin(math.pi * s));
  return a + dir * (len * s) + perp * lateral;
}

typedef _Mover = _Tok Function(double u, List<_Fx> fx);

/// One stretch of a token's script: [move] runs over [ms] from [start].
class _Seg {
  final double start;
  final double ms;
  final int end; // the square it rests on afterwards
  final _Mover move;
  const _Seg(this.start, this.ms, this.end, this.move);
}

class _Motion {
  final String title;
  final String subtitle;
  final List<_Seg> blue = [];
  final List<_Seg> red = [];
  double total = 0;

  _Motion(this.title, this.subtitle,
      {required double stepEvery,
      required _Mover Function(Color, int from, int to) step,
      required double ladderMs,
      required _Mover Function(Color, int foot, int top) ladder,
      required double snakeMs,
      required _Mover Function(Color, int head, int tail) snake}) {
    var c = 500.0;
    void walk(List<_Seg> track, Color color, int from, int to) {
      for (var sq = from; sq < to; sq++) {
        track.add(_Seg(c, stepEvery, sq + 1, step(color, sq, sq + 1)));
        c += stepEvery;
      }
    }

    walk(blue, _blue, 2, 5);
    blue.add(_Seg(c, ladderMs, 26, ladder(_blue, 5, 26)));
    c += ladderMs + 600;
    walk(red, _red, 39, 43);
    red.add(_Seg(c, snakeMs, 17, snake(_red, 43, 17)));
    total = c + snakeMs;
  }

  _Tok _at(List<_Seg> track, Color color, int startSquare, double ms,
      List<_Fx> fx) {
    var rest = startSquare;
    for (final seg in track) {
      if (ms < seg.start) break;
      if (ms < seg.start + seg.ms) {
        return seg.move((ms - seg.start) / seg.ms, fx);
      }
      rest = seg.end;
    }
    return _Tok(color, _cell(rest));
  }

  /// Tokens and effects at [ms]; the mover is drawn last (on top).
  (List<_Tok>, List<_Fx>) frame(double ms) {
    final fx = <_Fx>[];
    final b = _at(blue, _blue, 2, ms, fx);
    final r = _at(red, _red, 39, ms, fx);
    return (ms < red.first.start ? [r, b] : [b, r], fx);
  }
}

// The walk -------------------------------------------------------------------

/// Today: a 170 ms glide with an arc, then a rest until the next 240 ms step.
_Mover _stepNow(Color c, int from, int to) => (u, fx) {
      final g = (u * 240 / 170).clamp(0.0, 1.0);
      return _Tok(c, Offset.lerp(_cell(from), _cell(to), _easeOut(g))!,
          lift: 0.2 * math.sin(math.pi * g));
    };

/// Ludo's Skip (F14): a low hop per cell, 130 ms, no rests.
_Mover _stepSkip(Color c, int from, int to) => (u, fx) => _Tok(
      c,
      Offset.lerp(_cell(from), _cell(to), u)!,
      lift: 0.16 * math.sin(math.pi * u),
      sy: 1 - 0.08 * math.pow(2 * u - 1, 6).toDouble(),
    );

// The ladder -----------------------------------------------------------------

_Mover _ladderNow(Color c, int foot, int top) =>
    (u, fx) => _Tok(c, Offset.lerp(_cell(foot), _cell(top), _easeOut(u))!);

const _rungHops = 4;
const _rungMs = 125.0;
const _rungTotal = _rungHops * _rungMs + 260;

/// A: hop up rung by rung, then a pop and gold sparks at the top.
_Mover _ladderRungs(Color c, int foot, int top) => (u, fx) {
      final ms = u * _rungTotal;
      const climb = _rungHops * _rungMs;
      if (ms < climb) {
        final h = ms / _rungMs;
        final k = h.floor(), f = h - k;
        return _Tok(
          c,
          Offset.lerp(_cell(foot), _cell(top), (k + _smooth(f)) / _rungHops)!,
          lift: 0.13 * math.sin(math.pi * f),
        );
      }
      final p = (ms - climb) / (_rungTotal - climb);
      fx.add(_Sparks(_cell(top), p));
      final s = 1 + 0.25 * math.sin(math.pi * p);
      return _Tok(c, _cell(top), sx: s, sy: s);
    };

const _zipTotal = 110.0 + 340 + 260;

/// B: crouch, shoot up in one go with a trail, land with a bounce and ripple.
_Mover _ladderZip(Color c, int foot, int top) => (u, fx) {
      final ms = u * _zipTotal;
      final a = _cell(foot), b = _cell(top);
      if (ms < 110) {
        final p = math.sin(math.pi / 2 * ms / 110);
        return _Tok(c, a, sx: 1 + 0.18 * p, sy: 1 - 0.22 * p);
      }
      if (ms < 450) {
        final p = (ms - 110) / 340;
        final e = p < 0.5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2;
        for (var i = 3; i >= 1; i--) {
          final back = (e - 0.07 * i).clamp(0.0, 1.0);
          fx.add(_Ghost(Offset.lerp(a, b, back)!, 0.26 - 0.07 * i, c));
        }
        final stretch = math.sin(math.pi * p);
        return _Tok(c, Offset.lerp(a, b, e)!,
            sx: 1 - 0.12 * stretch, sy: 1 + 0.2 * stretch);
      }
      final p = (ms - 450) / 260;
      fx.add(_Ring(b, p, c));
      final wob = math.sin(math.pi * 2 * p) * (1 - p);
      return _Tok(c, b,
          sx: 1 + 0.16 * wob,
          sy: 1 - 0.16 * wob,
          lift: 0.1 * math.sin(math.pi * p) * (1 - p));
    };

// The snake ------------------------------------------------------------------

_Mover _snakeNow(Color c, int head, int tail) =>
    (u, fx) => _Tok(c, Offset.lerp(_cell(head), _cell(tail), _easeOut(u))!);

const _rideTotal = 170.0 + 720 + 250;

/// A: a shiver at the head, then the token rides the snake's own curves down,
/// spinning, and hops off the tail.
_Mover _snakeRide(Color c, int head, int tail) => (u, fx) {
      final ms = u * _rideTotal;
      if (ms < 170) {
        final p = ms / 170;
        return _Tok(
          c,
          _cell(head) + Offset(0.06 * math.sin(p * 6 * math.pi), 0),
          sx: 1 - 0.15 * p,
          sy: 1 - 0.15 * p,
        );
      }
      if (ms < 890) {
        final p = (ms - 170) / 720;
        final e = p * p * (1.6 - 0.6 * p); // speeds up, eases at the tail
        return _Tok(c, _snakeAt(head, tail, e),
            sx: 0.85, sy: 0.85, angle: -2 * math.pi * e);
      }
      final p = (ms - 890) / 250;
      final s = 0.85 + 0.15 * p;
      return _Tok(c, _cell(tail),
          sx: s, sy: s, lift: 0.16 * math.sin(math.pi * p));
    };

const _gulpTotal = 210.0 + 640 + 300;

/// B: the head swallows the token, a lump travels down the body, and the
/// token pops out of the tail, spinning.
_Mover Function(Color, int, int) _snakeGulp(Color snakeColor) =>
    (c, head, tail) => (u, fx) {
          final ms = u * _gulpTotal;
          if (ms < 210) {
            final p = ms / 210;
            fx.add(_Ring(_cell(head), p, const Color(0xFFE53935)));
            final s = 1 - _smooth(p);
            return _Tok(c, _cell(head), sx: s, sy: s);
          }
          if (ms < 850) {
            final p = _smooth((ms - 210) / 640);
            fx.add(_Blob(_snakeAt(head, tail, p), 0.24 - 0.12 * p, snakeColor));
            return _Tok(c, _cell(tail), sx: 0, sy: 0);
          }
          final p = (ms - 850) / 300;
          // Overshoots to 1.2, settles on 1.
          final s = p < 0.5
              ? 1.2 * _easeOut(p * 2)
              : 1.2 - 0.2 * _smooth((p - 0.5) * 2);
          return _Tok(c, _cell(tail),
              sx: s,
              sy: s,
              angle: 2 * math.pi * (1 - _easeOut(p)),
              lift: 0.2 * math.sin(math.pi * p));
        };

List<_Motion> _motions(Color snakeColor) => [
      _Motion('Now', 'a step every 240 ms; the climb and the slide are straight glides',
          stepEvery: 240,
          step: _stepNow,
          ladderMs: 420,
          ladder: _ladderNow,
          snakeMs: 480,
          snake: _snakeNow),
      _Motion('A · Rungs + Ride',
          'skips per cell (Ludo); hops up rung by rung; rides the snake\'s curves',
          stepEvery: 130,
          step: _stepSkip,
          ladderMs: _rungTotal,
          ladder: _ladderRungs,
          snakeMs: _rideTotal,
          snake: _snakeRide),
      _Motion('B · Zip + Swallow',
          'skips per cell (Ludo); shoots up the ladder; swallowed, out of the tail',
          stepEvery: 130,
          step: _stepSkip,
          ladderMs: _zipTotal,
          ladder: _ladderZip,
          snakeMs: _gulpTotal,
          snake: _snakeGulp(snakeColor)),
    ];

class _MotionColumn extends StatelessWidget {
  final _Motion motion;
  final ValueNotifier<double> clock; // seconds
  const _MotionColumn(this.motion, this.clock);

  @override
  Widget build(BuildContext context) => _Titled(
        motion.title,
        motion.subtitle,
        width: 6 * _motionCell,
        child: _Window(
          cell: _motionCell,
          cols: 6,
          rows: 5,
          board: (side) => ValueListenableBuilder<double>(
            valueListenable: clock,
            builder: (context, t, _) {
              final (tokens, fx) = motion.frame(t * 1000);
              return _MockBoard(
                  layout: _motionLayout, side: side, tokens: tokens, fx: fx);
            },
          ),
        ),
      );
}

const _motionCell = 64.0;
const double _fps = 50;

// ---------------------------------------------------------------------------
// Sheet helpers (as in the other mockup tests)
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const _ink = Color(0xFF222222);
const _soft = Color(0xFF666666);

/// The Redmi's screen in dp, and its system insets.
const _phone = Size(393, 851);
const _insets = EdgeInsets.only(top: 30, bottom: 16);

class _Titled extends StatelessWidget {
  final String title;
  final String subtitle;
  final double width;
  final Widget child;
  const _Titled(this.title, this.subtitle,
      {required this.width, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width + 10,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title,
              style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _ink)),
          SizedBox(
            height: 34,
            child: Text(subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                    fontFamily: AppTextStyles.fontFamily,
                    fontSize: 12,
                    color: _soft)),
          ),
          const SizedBox(height: 4),
          child,
        ]),
      );
}

class _Panel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _Panel(this.title, this.subtitle, this.child);

  @override
  Widget build(BuildContext context) => _Titled(
        title,
        subtitle,
        width: _phone.width,
        child: Container(
          decoration:
              BoxDecoration(border: Border.all(color: const Color(0xFF999999))),
          width: _phone.width,
          height: _phone.height,
          child: ClipRect(
            child: MediaQuery(
              data: const MediaQueryData(
                  size: _phone,
                  devicePixelRatio: _dpr,
                  padding: _insets,
                  viewPadding: _insets),
              child: child,
            ),
          ),
        ),
      );
}

class _Sheet extends StatelessWidget {
  final String heading;
  final List<Widget> panels;
  const _Sheet(this.heading, this.panels);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 12, left: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(heading,
                      style: const TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: _ink)),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final p in panels)
                      Padding(padding: const EdgeInsets.all(10), child: p),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

Directory _materialFontsDir() {
  final candidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final root?)
      '$root/bin/cache/artifacts/material_fonts',
  ];
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    dir = dir.parent;
  }
  for (final path in candidates) {
    if (Directory(path).existsSync()) return Directory(path);
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  Future<ByteData> read(String name) async =>
      ByteData.view((await File('${dir.path}/$name').readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI', 'sans-serif', 'Arial']) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('roboto-$w.ttf'));
    }
    await roboto.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('materialicons-regular.otf')))
      .load();
}

ThemeData _theme() {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(Brightness.light,
      skin: item.skinFor(Brightness.light),
      tokens: item.tokenSkin,
      dice: item.diceSkin,
      backdrop: BackdropSkin.standard);
}

Future<void> _snap(GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.5);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

String get _out => '${Directory.current.path}/screenshots/mockups/f19';

Future<GlobalKey> _mount(WidgetTester tester, Size surface, Widget home) async {
  tester.view.physicalSize = surface * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(SettingsScope(
    settings: SettingsController(themeMode: ThemeMode.light),
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(),
        home: home,
      ),
    ),
  ));
  return key;
}

Future<void> _still(WidgetTester tester, Size surface, List<Widget> panels,
    String heading, String name) async {
  debugDisableShadows = false;
  try {
    final key = await _mount(tester, surface, _Sheet(heading, panels));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => _snap(key, '$_out/$name.png'));
    print('$name → $_out/$name.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  } finally {
    debugDisableShadows = true;
  }
}

// ---------------------------------------------------------------------------

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const options = [
    (
      _Layout.corners,
      'layout_a',
      'A · Corners, as Ludo',
      'a row of cards above and below the board; the die moves to whoever\'s '
          'turn it is'
    ),
    (
      _Layout.below,
      'layout_b',
      'B · All below',
      'the board sits under the ad; every card (and the die) is under the '
          'board, near the thumb'
    ),
    (
      _Layout.chips,
      'layout_c',
      'C · Chips + turn card',
      'everyone is a chip above; one big card below shows whose turn it is, '
          'and the die never moves'
    ),
  ];
  for (final (layout, file, title, about) in options) {
    testWidgets(file, (tester) async {
      await _still(
        tester,
        const Size(3 * (393 + 30) + 30, 851 + 140),
        [
          _Panel('2 players', "Asha's roll", _MockSnl(layout, _two)),
          _Panel('3 players', 'a bot is thinking; Chitra still at the start',
              _MockSnl(layout, _three)),
          _Panel('4 players', 'Chitra finished 1st; Asha and Ben share a square',
              _MockSnl(layout, _four)),
        ],
        'F19 Q1 · $title: $about',
        file,
      );
    });
  }

  testWidgets('fan', (tester) async {
    const cells = {
      1: _colors,
      3: [AppColors.playerRed, AppColors.playerBlue],
      5: [AppColors.playerRed, AppColors.playerGreen, AppColors.playerAmber],
      7: _colors,
      14: [AppColors.playerGreen],
    };
    const layout = BoardLayout(snakes: {}, ladders: {});
    Widget window(List<_Tok> tokens) => _Window(
          cell: 78,
          cols: 8,
          rows: 2,
          board: (side) =>
              _MockBoard(layout: layout, side: side, tokens: tokens),
        );
    await _still(
      tester,
      const Size(2 * (8 * 78 + 30) + 30, 2 * 78 + 140),
      [
        _Titled('Now · ring',
            'full-size tokens on a small ring: they cover each other',
            width: 8 * 78, child: window(_ringed(cells))),
        _Titled('Fan, as Ludo',
            '2 side by side, 3 a triangle, 4 a square; smaller, none hidden',
            width: 8 * 78, child: window(_fanned(cells))),
      ],
      'F19 Q2 · Tokens sharing a square (4 at the start, then 2, 3 and 4)',
      'fan',
    );
  });

  testWidgets('motion frames', (tester) async {
    debugDisableShadows = false;
    try {
      final clock = ValueNotifier<double>(0);
      final snakeColor =
          CosmeticCatalog.board('classic').skinFor(Brightness.light).snlSnakes[0];
      final motions = _motions(snakeColor);
      final seconds =
          motions.map((m) => m.total).reduce(math.max) / 1000 + 1.0;
      final key = await _mount(
        tester,
        const Size(3 * (6 * _motionCell + 30) + 30, 5 * _motionCell + 140),
        _Sheet(
          'F19 Q3 · Motion: a 3 onto a ladder, then a 4 onto a snake',
          [for (final m in motions) _MotionColumn(m, clock)],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final dir = Directory('$_out/anim/motion');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      final frames = (seconds * _fps).round();
      for (var i = 0; i < frames; i++) {
        clock.value = i / _fps;
        await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
        final name = 'f_${i.toString().padLeft(3, '0')}.png';
        await tester.runAsync(() => _snap(key, '${dir.path}/$name'));
      }
      print('motion: $frames frames → ${dir.path}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    } finally {
      debugDisableShadows = true;
    }
  }, timeout: const Timeout(Duration(minutes: 15)));
}
