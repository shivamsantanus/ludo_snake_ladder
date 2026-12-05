// MOCKUP ONLY: a proposed Ludo screen redesign, rendered to PNG for review.
// Touches no app code; the board, die and player cards here are stand-ins
// drawn just for the picture. If approved, the real change goes into
// lib/games/ludo/ (ludo_screen.dart + ludo_board.dart).
//
//   flutter test tool/screenshots/mockup_ludo_redesign_test.dart
//
// Output: screenshots/mockups/{light,dark}/ludo_redesign_*.png
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';

// --- Vivid palette proposal --------------------------------------------------
const _red = Color(0xFFE53935);
const _green = Color(0xFF43A047);
const _yellow = Color(0xFFFBC02D);
const _blue = Color(0xFF1E88E5);

Color _deep(Color c, [double t = 0.22]) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, [double t = 0.3]) => Color.lerp(c, Colors.white, t)!;

// --- Variants under review ------------------------------------------------
/// What sits around the board.
enum _Frame {
  clean, // no frame: rounded board, soft shadow, hairline outline
  card, // board on an app-surface card, like the seat cards
  bezel, // slim dark bezel
}

/// How the active player's yard is marked (and what "blinks").
enum _Glow {
  dimOthers, // other yards fade; the active one stays full colour
  colourRing, // thick player-colour ring around the active inner box
  raised, // active inner box lifts with a player-colour glow
}

/// How a token that can move this turn is marked (replaces the spinning
/// dashed ring around the token).
enum _Mark {
  dashed, // today: dashed ring that spins
  glow, // soft halo in the player's colour that breathes
  sweep, // one bright arc sweeping round a faint track (spinner)
  ping, // rings ripple outward and fade (radar ping)
  pointer, // small bouncing arrow above the token
  lift, // token hovers and bobs above a landing ring
}

const _markInfo = {
  _Mark.dashed: ('Dashed ring', 'Today: dashes spin round'),
  _Mark.glow: ('Soft glow', 'Colour halo breathes in/out'),
  _Mark.sweep: ('Sweeping arc', 'One arc circles the token'),
  _Mark.ping: ('Ping', 'Rings ripple out and fade'),
  _Mark.pointer: ('Pointer', 'Arrow bounces above token'),
  _Mark.lift: ('Lift', 'Token hovers and bobs'),
};

// --- Fixtures ----------------------------------------------------------------
class _Seat {
  final String name;
  final Color color;
  final bool bot;
  final int home;
  const _Seat(this.name, this.color, {this.bot = false, this.home = 0});
}

enum _Corner { tl, tr, bl, br }

class _Scene {
  final Map<_Corner, _Seat> seats;
  final _Corner active;
  final int dieValue; // 0 = blank "roll me" face
  final bool armed; // countdown ring showing
  final List<_Tok> tokens;
  /// Card-edge timer (T2): fraction of the turn time left; null = no timer.
  final double? timerLeft;
  /// Just rolled a 6: gold burst on the die + "Again!" tag.
  final bool six;
  const _Scene(this.seats, this.active, this.dieValue, this.armed, this.tokens,
      {this.timerLeft, this.six = false});
}

class _Tok {
  final Color color;
  final Offset cell; // centre, in grid-cell units
  final bool movable;
  const _Tok(this.color, this.cell, {this.movable = false});
}

// Yard slot centres (grid units) per corner.
List<Offset> _slots(int row0, int col0) => [
      Offset(col0 + 2.0, row0 + 2.0),
      Offset(col0 + 4.0, row0 + 2.0),
      Offset(col0 + 2.0, row0 + 4.0),
      Offset(col0 + 4.0, row0 + 4.0),
    ];
final _redSlots = _slots(0, 0);
final _greenSlots = _slots(0, 9);
final _yellowSlots = _slots(9, 9);
final _blueSlots = _slots(9, 0);

const _fourSeats = {
  _Corner.tl: _Seat('Asha', _red, home: 1),
  _Corner.tr: _Seat('Ben', _green),
  _Corner.bl: _Seat('Bot 4', _blue, bot: true),
  _Corner.br: _Seat('Chen', _yellow),
};

List<_Tok> _midGameTokens({required bool redMovable}) => [
      _Tok(_red, _redSlots[0]),
      _Tok(_red, const Offset(4.5, 6.5), movable: redMovable),
      _Tok(_red, const Offset(8.5, 3.5), movable: redMovable),
      _Tok(_green, _greenSlots[0]),
      _Tok(_green, _greenSlots[3]),
      const _Tok(_green, Offset(7.5, 3.5)),
      const _Tok(_green, Offset(2.5, 8.5)),
      _Tok(_yellow, _yellowSlots[0]),
      _Tok(_yellow, _yellowSlots[1]),
      _Tok(_yellow, _yellowSlots[3]),
      const _Tok(_yellow, Offset(6.5, 10.5)),
      _Tok(_blue, _blueSlots[1]),
      _Tok(_blue, _blueSlots[2]),
      const _Tok(_blue, Offset(10.5, 6.5)),
      const _Tok(_blue, Offset(6.5, 1.5)),
    ];

final _scenes = <String, _Scene>{
  'ludo_redesign_1_your_turn': _Scene(_fourSeats, _Corner.tl, 0, true,
      _midGameTokens(redMovable: false)),
  'ludo_redesign_2_pick_token': _Scene(_fourSeats, _Corner.tl, 6, false,
      _midGameTokens(redMovable: true)),
  'ludo_redesign_3_bot_turn': _Scene(_fourSeats, _Corner.bl, 3, false,
      _midGameTokens(redMovable: false)),
  'ludo_redesign_4_two_players': _Scene(
    const {
      _Corner.tl: _Seat('Asha', _red),
      _Corner.tr: _Seat('Ben', _green),
    },
    _Corner.tr,
    0,
    true,
    [
      for (final s in _redSlots) _Tok(_red, s),
      for (final s in _greenSlots) _Tok(_green, s),
    ],
  ),
};

// The approved combination: clean frame, colour-ring yard, Lift tokens,
// toss-and-bounce die with the 6 burst, card-edge timer (10 s turn).
final _finalScenes = <String, _Scene>{
  'final_1_your_roll': _Scene(_fourSeats, _Corner.tl, 0, true,
      _midGameTokens(redMovable: false),
      timerLeft: 0.6),
  'final_2_rolled_six': _Scene(_fourSeats, _Corner.tl, 6, false,
      _midGameTokens(redMovable: true),
      timerLeft: 0.9, six: true),
  'final_3_timer_running_out': _Scene(_fourSeats, _Corner.tl, 0, true,
      _midGameTokens(redMovable: false),
      timerLeft: 0.15),
  'final_4_bot_turn': _Scene(_fourSeats, _Corner.bl, 3, false,
      _midGameTokens(redMovable: false)),
  'final_5_two_players': _Scene(
    const {
      _Corner.tl: _Seat('Asha', _red),
      _Corner.tr: _Seat('Ben', _green),
    },
    _Corner.tr,
    0,
    true,
    [
      for (final s in _redSlots) _Tok(_red, s),
      for (final s in _greenSlots) _Tok(_green, s),
    ],
    timerLeft: 0.8,
  ),
};

// --- Screen ------------------------------------------------------------------
class _MockLudoScreen extends StatelessWidget {
  final _Scene scene;
  final _Frame frame;
  final _Glow glow;
  const _MockLudoScreen(this.scene,
      {this.frame = _Frame.clean,
      this.glow = _Glow.dimOthers,
      this.mark = _Mark.dashed});
  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget card(_Corner c) {
      final seat = scene.seats[c];
      if (seat == null) {
        return const Expanded(flex: 2, child: SizedBox(height: 68));
      }
      // The active player's card widens so the die + status fit beside the name.
      return Expanded(
        flex: c == scene.active ? 3 : 2,
        child: _SeatCard(
          seat: seat,
          active: c == scene.active,
          dieOnRight: c == _Corner.tl || c == _Corner.bl,
          dieValue: scene.dieValue,
          armed: scene.armed,
          timerLeft: c == scene.active ? scene.timerLeft : null,
          six: c == scene.active && scene.six,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ludo')),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.paper,
              Color.lerp(palette.paperDeep, AppColors.primary, 0.22)!,
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const BannerAdSlot(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(children: [
                        card(_Corner.tl),
                        const SizedBox(width: 10),
                        card(_Corner.tr),
                      ]),
                      const SizedBox(height: 12),
                      _BoardFrame(
                        tokens: scene.tokens,
                        active: scene.seats[scene.active]!.color,
                        frame: frame,
                        glow: glow,
                        mark: mark,
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        card(_Corner.bl),
                        const SizedBox(width: 10),
                        card(_Corner.br),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatCard extends StatelessWidget {
  final _Seat seat;
  final bool active;
  final bool dieOnRight;
  final int dieValue;
  final bool armed;
  final double? timerLeft;
  final bool six;

  const _SeatCard({
    required this.seat,
    required this.active,
    required this.dieOnRight,
    required this.dieValue,
    required this.armed,
    this.timerLeft,
    this.six = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final c = seat.color;
    final avatar = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light(c, 0.15), _deep(c, 0.15)],
        ),
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: seat.bot
          ? const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 20)
          : Text(seat.name[0],
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17)),
    );

    final status = active
        ? (seat.bot
            ? 'Thinking…'
            : six
                ? 'Rolled a 6!'
                : (armed ? 'Your roll' : 'Pick a token'))
        : null;

    final info = Expanded(
      child: Column(
        crossAxisAlignment:
            dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(seat.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: palette.ink)),
          const SizedBox(height: 4),
          if (status != null)
            Text(status,
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _deep(c, 0.1)))
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < seat.home ? c : c.withValues(alpha: 0.18),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

    final die = SizedBox(
      width: 52,
      height: 52,
      child: active
          ? _MockDie(
              color: c,
              value: dieValue,
              // The old ring-round-the-die timer only when there's no
              // card-edge timer.
              armed: armed && timerLeft == null,
              six: six,
            )
          : null,
    );

    final children = <Widget>[
      avatar,
      const SizedBox(width: 10),
      info,
      if (active) die,
    ];

    final timer = timerLeft;
    final edgeColor = timer == null
        ? c
        : timer > 0.5
            ? c
            : timer > 0.25
                ? const Color(0xFFFB8C00)
                : const Color(0xFFD32F2F);

    Widget cardBox = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? Color.lerp(palette.surface, c, 0.14) : palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          // With the card-edge timer, the full border is a faint track and
          // the running-down part is painted on top.
          color: active
              ? (timer != null ? c.withValues(alpha: 0.22) : c)
              : palette.surfaceLine,
          width: active ? 2.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: active ? c.withValues(alpha: 0.35) : const Color(0x143A342B),
            blurRadius: active ? 16 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Opacity(
        opacity: active ? 1 : 0.85,
        child: Row(
          children: dieOnRight ? children : children.reversed.toList(),
        ),
      ),
    );

    if (timer != null) {
      cardBox = CustomPaint(
        foregroundPainter: _CardEdgeTimer(timer, edgeColor),
        child: cardBox,
      );
    }
    if (six) {
      cardBox = Stack(clipBehavior: Clip.none, children: [
        cardBox,
        Positioned(
          top: -10,
          right: dieOnRight ? 12 : null,
          left: dieOnRight ? null : 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF2B705),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: const Text('Again!',
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white)),
          ),
        ),
      ]);
    }
    return cardBox;
  }
}

/// T2 card-edge timer: the card's border runs down clockwise from top-centre,
/// turning orange then red as time runs out.
class _CardEdgeTimer extends CustomPainter {
  final double left;
  final Color color;
  _CardEdgeTimer(this.left, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1.25), const Radius.circular(18));
    // Rebuild the outline starting at top-centre so the run-down reads like a
    // clock hand.
    final w = size.width, h = size.height;
    const rad = 18.0, i = 1.25;
    final path = Path()
      ..moveTo(w / 2, i)
      ..lineTo(w - rad, i)
      ..arcToPoint(Offset(w - i, rad), radius: const Radius.circular(rad - i))
      ..lineTo(w - i, h - rad)
      ..arcToPoint(Offset(w - rad, h - i), radius: const Radius.circular(rad - i))
      ..lineTo(rad, h - i)
      ..arcToPoint(Offset(i, h - rad), radius: const Radius.circular(rad - i))
      ..lineTo(i, rad)
      ..arcToPoint(const Offset(rad, i), radius: const Radius.circular(rad - i))
      ..close();
    assert(rr.width > 0);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * left),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_CardEdgeTimer old) => old.left != left || old.color != color;
}

class _MockDie extends StatelessWidget {
  final Color color;
  final int value;
  final bool armed;
  final bool six;
  const _MockDie(
      {required this.color,
      required this.value,
      required this.armed,
      this.six = false});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: armed
          ? _RingPainter(color: _deep(color), progress: 0.7)
          : six
              ? _SixBurst()
              : null,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_light(color), color],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _deep(color), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 5, offset: Offset(0, 2)),
            ],
          ),
          child: CustomPaint(painter: _PipsPainter(value)),
        ),
      ),
    );
  }
}

/// Gold burst behind a die that just rolled a 6.
class _SixBurst extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const gold = Color(0xFFF2B705);
    final c = size.center(Offset.zero);
    const r = 24.0;
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = gold);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      canvas.drawLine(
          c + Offset(math.cos(a), math.sin(a)) * (r + 3),
          c + Offset(math.cos(a), math.sin(a)) * (r + 9),
          Paint()
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = gold);
    }
  }

  @override
  bool shouldRepaint(_SixBurst old) => false;
}

class _PipsPainter extends CustomPainter {
  final int value;
  _PipsPainter(this.value);
  @override
  void paint(Canvas canvas, Size s) {
    const layouts = {
      1: [Offset(.5, .5)],
      2: [Offset(.2, .2), Offset(.8, .8)],
      3: [Offset(.2, .2), Offset(.5, .5), Offset(.8, .8)],
      4: [Offset(.2, .2), Offset(.8, .2), Offset(.2, .8), Offset(.8, .8)],
      5: [Offset(.2, .2), Offset(.8, .2), Offset(.5, .5), Offset(.2, .8), Offset(.8, .8)],
      6: [Offset(.2, .2), Offset(.8, .2), Offset(.2, .5), Offset(.8, .5), Offset(.2, .8), Offset(.8, .8)],
    };
    final p = Paint()..color = Colors.white;
    for (final o in layouts[value] ?? const <Offset>[]) {
      canvas.drawCircle(Offset(o.dx * s.width, o.dy * s.height), s.width * 0.1, p);
    }
  }

  @override
  bool shouldRepaint(_PipsPainter old) => old.value != value;
}

class _RingPainter extends CustomPainter {
  final Color color;
  final double progress;
  _RingPainter({required this.color, required this.progress});
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color.withValues(alpha: 0.18));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
        2 * math.pi * progress, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

// --- Board -------------------------------------------------------------------
class _BoardFrame extends StatelessWidget {
  final List<_Tok> tokens;
  final Color active;
  final _Frame frame;
  final _Glow glow;
  final _Mark mark;
  const _BoardFrame({
    required this.tokens,
    required this.active,
    required this.frame,
    required this.glow,
    this.mark = _Mark.dashed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final board = AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final cell = box.maxWidth / 15;
        return Stack(children: [
          Positioned.fill(
              child: CustomPaint(painter: _VividBoardPainter(active, glow))),
          for (final t in tokens)
            Positioned(
              left: t.cell.dx * cell - cell * (t.movable ? 0.5 : 0.37),
              top: t.cell.dy * cell - cell * (t.movable ? 0.5 : 0.37),
              width: cell * (t.movable ? 1.0 : 0.74),
              height: cell * (t.movable ? 1.0 : 0.74),
              child: _MockToken(t.color, cell * 0.74, t.movable, mark: mark),
            ),
        ]);
      }),
    );

    switch (frame) {
      case _Frame.clean:
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x22000000)),
            boxShadow: const [
              BoxShadow(color: Color(0x2E3A342B), blurRadius: 22, offset: Offset(0, 8)),
            ],
          ),
          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: board),
        );
      case _Frame.card:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.surfaceLine),
            boxShadow: const [
              BoxShadow(color: Color(0x1F3A342B), blurRadius: 20, offset: Offset(0, 8)),
            ],
          ),
          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: board),
        );
      case _Frame.bezel:
        return Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xFF2E2925),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 8)),
            ],
          ),
          child: ClipRRect(borderRadius: BorderRadius.circular(13), child: board),
        );
    }
  }
}

class _MockToken extends StatelessWidget {
  final Color color;
  final double disc;
  final bool movable;
  final _Mark mark;
  const _MockToken(this.color, this.disc, this.movable,
      {this.mark = _Mark.dashed});

  @override
  Widget build(BuildContext context) {
    final d = Container(
      width: disc,
      height: disc,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [_light(color, 0.55), color, _deep(color, 0.3)],
          stops: const [0, 0.55, 1],
        ),
        border: Border.all(color: Colors.white, width: disc * 0.06),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
      child: Icon(Icons.star_rounded, color: Colors.white, size: disc * 0.58),
    );
    if (!movable) return d;
    final lifted = mark == _Mark.lift;
    return CustomPaint(
      painter: _MarkPainter(mark, color, disc, behind: true),
      foregroundPainter: _MarkPainter(mark, color, disc, behind: false),
      child: Center(
        child: Transform.translate(
          offset: Offset(0, lifted ? -disc * 0.28 : 0),
          child: d,
        ),
      ),
    );
  }
}

/// Paints one token-highlight design. [behind] = under the disc, else on top.
class _MarkPainter extends CustomPainter {
  final _Mark mark;
  final Color color;
  final double disc;
  final bool behind;
  _MarkPainter(this.mark, this.color, this.disc, {required this.behind});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = disc / 2;
    final deep = _deep(color, 0.35);
    Paint stroke(Color col, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = col;

    switch (mark) {
      case _Mark.dashed:
        if (behind) return;
        final sw = disc * 0.09;
        final rect = Rect.fromCircle(center: c, radius: r + sw * 1.4);
        const n = 9, seg = 2 * math.pi / n;
        for (var i = 0; i < n; i++) {
          canvas.drawArc(rect, i * seg + 0.3, seg * 0.55, false, stroke(deep, sw));
        }
      case _Mark.glow:
        if (!behind) return;
        canvas.drawCircle(
            c,
            r * 1.55,
            Paint()
              ..color = _light(color, 0.2).withValues(alpha: 0.75)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, disc * 0.22));
        canvas.drawCircle(c, r * 1.22, stroke(Colors.white, disc * 0.07));
      case _Mark.sweep:
        if (behind) return;
        final sw = disc * 0.09;
        final ring = r + sw * 1.4;
        canvas.drawCircle(c, ring, stroke(color.withValues(alpha: 0.22), sw));
        final rect = Rect.fromCircle(center: c, radius: ring);
        canvas.drawArc(rect, -math.pi / 2, math.pi * 0.7, false, stroke(deep, sw));
        // Bright head on the leading end.
        const a = -math.pi / 2 + math.pi * 0.7;
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * ring, sw * 0.9,
            Paint()..color = deep);
      case _Mark.ping:
        if (!behind) return;
        canvas.drawCircle(c, r * 1.25, stroke(deep.withValues(alpha: 0.85), disc * 0.08));
        canvas.drawCircle(c, r * 1.6, stroke(color.withValues(alpha: 0.45), disc * 0.06));
        canvas.drawCircle(c, r * 1.95, stroke(color.withValues(alpha: 0.18), disc * 0.045));
      case _Mark.pointer:
        if (behind) return;
        final tipY = c.dy - r * 1.18;
        final h = disc * 0.42, w = disc * 0.52;
        final path = Path()
          ..moveTo(c.dx, tipY)
          ..lineTo(c.dx - w / 2, tipY - h)
          ..lineTo(c.dx + w / 2, tipY - h)
          ..close();
        canvas.drawPath(path, Paint()..color = deep);
        canvas.drawPath(
            path, stroke(Colors.white, disc * 0.06)..strokeJoin = StrokeJoin.round);
      case _Mark.lift:
        if (!behind) return;
        final ground = c + Offset(0, r * 0.55);
        canvas.drawOval(
            Rect.fromCenter(center: ground, width: disc * 1.15, height: disc * 0.42),
            stroke(deep.withValues(alpha: 0.8), disc * 0.07));
        canvas.drawOval(
            Rect.fromCenter(center: ground, width: disc * 0.7, height: disc * 0.22),
            Paint()
              ..color = const Color(0x55000000)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, disc * 0.06));
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}

/// Close-up comparison sheet: each token-highlight design, big, on a strip of
/// board cells next to a plain (not movable) token.
class _MarkSheet extends StatelessWidget {
  const _MarkSheet();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget tile(_Mark m) {
      final (title, note) = _markInfo[m]!;
      const cell = 48.0;
      return Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.surfaceLine),
        ),
        child: Column(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: cell * 3,
              height: cell * 2,
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _CellsPainter(cell))),
                const Positioned(
                  left: cell * 0.5 - cell * 0.37,
                  top: cell * 1.0 - cell * 0.37,
                  width: cell * 0.74,
                  height: cell * 0.74,
                  child: _MockToken(_blue, cell * 0.74, false),
                ),
                Positioned(
                  left: cell * 2.0 - cell * 0.75,
                  top: cell * 1.1 - cell * 0.75,
                  width: cell * 1.5,
                  height: cell * 1.5,
                  child: _MockToken(_red, cell * 0.74, true, mark: m),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15, color: palette.ink)),
          const SizedBox(height: 2),
          Text(note,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: palette.inkSoft)),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Movable-token designs')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.82,
          physics: const NeverScrollableScrollPhysics(),
          children: [for (final m in _Mark.values) tile(m)],
        ),
      ),
    );
  }
}

class _CellsPainter extends CustomPainter {
  final double cell;
  _CellsPainter(this.cell);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFDCD3C1);
    for (var x = 0.0; x < size.width; x += cell) {
      for (var y = 0.0; y < size.height; y += cell) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), line);
      }
    }
  }

  @override
  bool shouldRepaint(_CellsPainter old) => false;
}

class _VividBoardPainter extends CustomPainter {
  final Color active;
  final _Glow glow;
  _VividBoardPainter(this.active, this.glow);

  static const _line = Color(0xFFDCD3C1);
  static const _safeFill = Color(0xFFF1EADB);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 15;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    final line = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    Rect r(int row, int col) => Rect.fromLTWH(col * cell, row * cell, cell, cell);
    void fill(int row, int col, Color c) {
      canvas.drawRect(r(row, col), Paint()..color = c);
    }

    // Track grid (all cross-arm cells).
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        final inV = col >= 6 && col <= 8;
        final inH = row >= 6 && row <= 8;
        final centre = inV && inH;
        if ((inV || inH) && !centre) canvas.drawRect(r(row, col), line);
      }
    }

    // Home lanes: solid colour, deepening toward the centre.
    for (var i = 1; i <= 5; i++) {
      final t = (i - 1) / 4 * 0.18;
      fill(7, i, _deep(_red, t)); // red lane →
      fill(i, 7, _deep(_green, t)); // green lane ↓
      fill(7, 14 - i, _deep(_yellow, t)); // yellow lane ←
      fill(14 - i, 7, _deep(_blue, t)); // blue lane ↑
    }
    // Start squares + arrows.
    final starts = {
      _red: (6, 1, const Offset(1, 0)),
      _green: (1, 8, const Offset(0, 1)),
      _yellow: (8, 13, const Offset(-1, 0)),
      _blue: (13, 6, const Offset(0, -1)),
    };
    starts.forEach((c, s) {
      fill(s.$1, s.$2, c);
      _arrow(canvas, r(s.$1, s.$2).center, cell * 0.3, s.$3);
    });
    // Safe squares: tinted with a star.
    for (final s in const [(8, 2), (2, 6), (6, 12), (12, 8)]) {
      fill(s.$1, s.$2, _safeFill);
      _star(canvas, r(s.$1, s.$2).center, cell * 0.36, const Color(0xFFB3A68C));
    }
    // Re-stroke lines over the fills.
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        final inV = col >= 6 && col <= 8;
        final inH = row >= 6 && row <= 8;
        if ((inV || inH) && !(inV && inH)) {
          canvas.drawRect(r(row, col), line..color = _line.withValues(alpha: 0.8));
        }
      }
    }

    _yard(canvas, cell, _red, 0, 0);
    _yard(canvas, cell, _green, 0, 9);
    _yard(canvas, cell, _yellow, 9, 9);
    _yard(canvas, cell, _blue, 9, 0);
    _centre(canvas, cell);
  }

  void _yard(Canvas canvas, double cell, Color base, int row0, int col0) {
    final isActive = base == active;
    // "Dim the others": inactive yards fade toward the board's warm grey.
    final yardColor = glow == _Glow.dimOthers && !isActive
        ? Color.lerp(base, const Color(0xFFE6E0D4), 0.55)!
        : base;
    final outer = Rect.fromLTWH(col0 * cell, row0 * cell, 6 * cell, 6 * cell);
    canvas.drawRect(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light(yardColor, 0.08), _deep(yardColor, 0.18)],
        ).createShader(outer),
    );
    final inner = Rect.fromLTWH((col0 + 1) * cell, (row0 + 1) * cell, 4 * cell, 4 * cell);
    var innerRR = RRect.fromRectAndRadius(inner, Radius.circular(cell * 0.45));

    final raised = glow == _Glow.raised && isActive;
    if (raised) {
      // Lifted: a little larger, with a soft glow in a light tint of the
      // player's colour (not white), and a deeper drop shadow.
      innerRR = innerRR.inflate(cell * 0.12);
      canvas.drawRRect(
        innerRR.inflate(cell * 0.1),
        Paint()
          ..color = _light(base, 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.35),
      );
      canvas.drawRRect(innerRR.shift(Offset(0, cell * 0.22)),
          Paint()
            ..color = _deep(base, 0.5).withValues(alpha: 0.55)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.18));
    } else {
      canvas.drawRRect(innerRR.shift(Offset(0, cell * 0.08)),
          Paint()..color = _deep(yardColor, 0.4).withValues(alpha: 0.45));
    }
    canvas.drawRRect(innerRR, Paint()..color = Colors.white);

    if (glow == _Glow.colourRing && isActive) {
      // Thick ring in the player's deep colour hugging the inner box; on
      // device it would pulse in thickness instead of a white glow.
      canvas.drawRRect(
        innerRR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.22
          ..color = _deep(base, 0.25),
      );
      canvas.drawRRect(
        innerRR.inflate(cell * 0.24),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.08
          ..color = _light(base, 0.45),
      );
    }

    for (final s in _slots(row0, col0)) {
      final c = Offset(s.dx * cell, s.dy * cell);
      canvas.drawCircle(c, cell * 0.42, Paint()..color = yardColor.withValues(alpha: 0.14));
      canvas.drawCircle(c, cell * 0.42, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.08
        ..color = yardColor.withValues(alpha: 0.55));
    }
  }

  void _centre(Canvas canvas, double cell) {
    final x0 = 6 * cell, x1 = 9 * cell, y0 = 6 * cell, y1 = 9 * cell;
    final c = Offset(7.5 * cell, 7.5 * cell);
    void tri(Offset a, Offset b, Color col) {
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(c.dx, c.dy)
          ..close(),
        Paint()
          ..shader = RadialGradient(colors: [_deep(col, 0.15), col], radius: 0.8)
              .createShader(Rect.fromCircle(center: c, radius: cell * 1.5)),
      );
    }

    tri(Offset(x0, y0), Offset(x0, y1), _red);
    tri(Offset(x0, y0), Offset(x1, y0), _green);
    tri(Offset(x1, y0), Offset(x1, y1), _yellow);
    tri(Offset(x0, y1), Offset(x1, y1), _blue);
    canvas.drawCircle(c, cell * 0.62, Paint()..color = Colors.white);
    canvas.drawCircle(c, cell * 0.62, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.08
      ..color = const Color(0xFFE0B13A));
    _star(canvas, c, cell * 0.42, const Color(0xFFF2B705));
  }

  void _star(Canvas canvas, Offset c, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? radius : radius * 0.42;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  void _arrow(Canvas canvas, Offset c, double s, Offset dir) {
    final perp = Offset(-dir.dy, dir.dx);
    final tip = c + dir * s, back = c - dir * (s * 0.7);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo((back + perp * s * 0.8).dx, (back + perp * s * 0.8).dy)
        ..lineTo((back - perp * s * 0.8).dx, (back - perp * s * 0.8).dy)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_VividBoardPainter old) =>
      old.active != active || old.glow != glow;
}

// --- Harness -----------------------------------------------------------------
Directory _fontsDir() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    for (final p in ['material_fonts', 'artifacts/material_fonts']) {
      final d = Directory('${dir.path}/$p');
      if (d.existsSync()) return d;
    }
    dir = dir.parent;
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _fontsDir();
  Future<ByteData> read(String n) async =>
      ByteData.view((await File('${dir.path}/$n').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf')))
      .load();
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);

  // Side-by-side options for the frame and the active-yard highlight, all on
  // the "your turn" scene.
  final variants = <String, (_Frame, _Glow)>{
    'frame_A_clean': (_Frame.clean, _Glow.dimOthers),
    'frame_B_card': (_Frame.card, _Glow.dimOthers),
    'frame_C_bezel': (_Frame.bezel, _Glow.dimOthers),
    'highlight_1_dim_others': (_Frame.clean, _Glow.dimOthers),
    'highlight_2_colour_ring': (_Frame.clean, _Glow.colourRing),
    'highlight_3_raised': (_Frame.clean, _Glow.raised),
  };
  final scene = _scenes['ludo_redesign_1_your_turn']!;

  // Movable-token designs: a close-up sheet, plus each one on the full
  // "pick a token" screen.
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('token sheet (${mode.name})', (tester) async {
      await _render(tester, mode, const _MarkSheet(),
          'variants/${mode.name}/token_0_closeup_sheet');
    });
  }
  final pick = _scenes['ludo_redesign_2_pick_token']!;
  for (final m in _Mark.values) {
    testWidgets('token ${m.name}', (tester) async {
      await _render(tester, ThemeMode.light, _MockLudoScreen(pick, mark: m),
          'variants/light/token_${m.index + 1}_${m.name}');
    });
  }
  for (final v in variants.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('variant ${v.key} (${mode.name})', (tester) async {
        await _render(tester, mode,
            _MockLudoScreen(scene, frame: v.value.$1, glow: v.value.$2),
            'variants/${mode.name}/${v.key}');
      });
    }
  }

  for (final entry in _finalScenes.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${entry.key} (${mode.name})', (tester) async {
        await _render(
            tester,
            mode,
            _MockLudoScreen(entry.value,
                frame: _Frame.clean, glow: _Glow.colourRing, mark: _Mark.lift),
            'final/${mode.name}/${entry.key}');
      });
    }
  }

  for (final entry in _scenes.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${entry.key} (${mode.name})', (tester) async {
        await _render(tester, mode, _MockLudoScreen(entry.value),
            '${mode.name}/${entry.key}');
      });
    }
  }
}

Future<void> _render(
    WidgetTester tester, ThemeMode mode, Widget home, String path,
    {Size size = const Size(360, 800)}) async {
  debugDisableShadows = false;
  try {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    const pad = FakeViewPadding(top: 48, bottom: 32);
    tester.view.padding = pad;
    tester.view.viewPadding = pad;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: home,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('../../screenshots/mockups/$path.png'),
    );
  } finally {
    debugDisableShadows = true;
  }
}
