// Review renders: online rematch + quick emotes (F5).
//
//   flutter test tool/screenshots/mockup_f5_test.dart
//
// Mockup only. Underneath are the REAL GameResultView, RoomLobbyScreen and an
// online LudoScreen (in-memory room: host Hana, guest Gus, one bot); the new
// buttons, ready chips, emote tray and bubbles are stand-ins drawn on top, so
// the options can be compared without touching lib/.
//
// Emoji use Windows' Segoe UI Emoji here; a phone shows its own emoji style.
//
// → screenshots/mockups/f5/{rematch,emotes}_{light,dark}.png
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_match.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/screens/lobby_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _red = AppColors.playerRed;

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

TextStyle _e(double size) => TextStyle(
    fontFamily: 'Emoji', fontSize: size, height: 1.1, color: Colors.black);

// The candidate emote sets.
const _emoji = ['👍', '😂', '😮', '😭', '😠', '🎉'];
const _emojiMore = ['🙏', '😎'];
const _words = ['Hi!', 'Nice move!', 'Lucky!', 'Oops', 'Hurry up!', 'Good game'];
const _mixedWords = ['Nice move!', 'Lucky!', 'Hurry up!', 'Good game'];

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

/// In-memory room: host Hana, guest Gus, one bot, signed in as [as].
Future<(MemoryOnlineBackend, Room)> _room(WidgetTester tester,
    {bool start = false, String as = 'host', int bots = 1}) async {
  late MemoryOnlineBackend backend;
  late Room room;
  await tester.runAsync(() async {
    backend = MemoryOnlineBackend(random: Random(3));
    backend.debugSignInAs('host');
    room = await backend.createRoom(
        gameType: GameStorage.ludo, hostName: 'Hana');
    backend.debugSignInAs('guest');
    await backend.joinRoom(code: room.code, name: 'Gus');
    backend.debugSignInAs('host');
    for (var i = 0; i < bots; i++) {
      room = await backend.addBot(room.code);
    }
    if (start) room = await backend.startMatch(room.code);
    backend.debugSignInAs(as);
  });
  addTearDown(() => tester.runAsync(backend.dispose));
  return (backend, room);
}

Widget _onlineLudo(MemoryOnlineBackend backend, Room room) {
  final players = room.playersAsSeenBy('host');
  final game = LudoGame(players);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 46;
  t['p2']![0].steps = 22;
  if (t['p3'] case final p3?) p3[0].steps = 30;
  return LudoScreen(
    players: players,
    existingGame: game,
    online: OnlineMatch(
        backend: backend, room: room, uid: 'host', dice: Dice(seed: 2)),
  );
}

const _standings = [
  ResultStanding(
      rank: 1, name: 'Hana', color: _red, detail: 'Finished', isWinner: true),
  ResultStanding(
      rank: 2,
      name: 'Bot 3',
      color: AppColors.playerAmber,
      detail: 'Finished',
      isWinner: false),
  ResultStanding(
      rank: 3,
      name: 'Gus',
      color: AppColors.playerGreen,
      detail: '3 / 4 home',
      isWinner: false),
];

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

enum _Kind { primary, outlined, plain }

class _Btn extends StatelessWidget {
  final IconData icon;
  final String label;
  final _Kind kind;
  final Color accent;
  const _Btn(this.icon, this.label, this.kind, {this.accent = _red});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = switch (kind) {
      _Kind.primary => Colors.white,
      _Kind.outlined => p.ink,
      _Kind.plain => p.inkSoft,
    };
    return Container(
      height: kind == _Kind.primary ? 56 : 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: kind == _Kind.primary ? accent : null,
        borderRadius: AppRadii.buttonRadius,
        border: kind == _Kind.outlined
            ? Border.all(color: p.surfaceLine, width: 1.5)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: fg),
          const SizedBox(width: 8),
          Text(label, style: _t(16, FontWeight.w700, fg)),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      textAlign: TextAlign.center,
      style: _t(12.5, FontWeight.w500, context.palette.inkSoft));
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
            strokeWidth: 2.4, value: 0.7, color: context.palette.inkSoft),
      );
}

/// The real result view, with a stand-in button area pinned over its own.
class _Result extends StatelessWidget {
  final Widget? bottom;
  const _Result({this.bottom});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.only(top: 24),
              child: GameResultView(
                winnerName: 'Hana',
                accent: _red,
                standings: _standings,
                onBackToMenu: () {},
              ),
            ),
          ),
          if (bottom != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(24, 14, 24, 20 + _pad.bottom),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [bg.withValues(alpha: 0), bg, bg],
                    stops: const [0, 0.12, 1],
                  ),
                ),
                child: bottom,
              ),
            ),
        ],
      ),
    );
  }
}

/// "Who's in" chips for the ready-up option.
class _ReadyRow extends StatelessWidget {
  final bool gusReady;
  final bool hanaReady;
  const _ReadyRow({required this.gusReady, required this.hanaReady});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget chip(String name, Color c, bool ready) => Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
          decoration: BoxDecoration(
            color: ready ? c.withValues(alpha: 0.14) : p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: ready ? c.withValues(alpha: 0.6) : p.surfaceLine,
                width: 1.4),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(name, style: _t(13, FontWeight.w700, p.ink)),
            const SizedBox(width: 5),
            ready
                ? Icon(Icons.check_circle_rounded, size: 16, color: c)
                : Icon(Icons.more_horiz_rounded, size: 16, color: p.inkSoft),
          ]),
        );
    return Column(children: [
      Text('Playing again', style: _t(12, FontWeight.w700, p.inkSoft)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
        chip('Hana', _red, hanaReady),
        chip('Gus', AppColors.playerGreen, gusReady),
        chip('Bot 3', AppColors.playerAmber, true),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Rematch phones
// ---------------------------------------------------------------------------

Widget _rematchNow() => const _Result();

Widget _rematchAHost(String code) => _Result(
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        const _Btn(Icons.refresh_rounded, 'Rematch', _Kind.primary),
        const SizedBox(height: 6),
        _Note('Everyone goes back to room $code'),
        const SizedBox(height: 4),
        const _Btn(Icons.logout_rounded, 'Close room', _Kind.plain),
      ]),
    );

class _WaitLine extends StatelessWidget {
  final String text;
  const _WaitLine(this.text);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.buttonRadius,
        border: Border.all(color: p.surfaceLine),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const _Spinner(),
        const SizedBox(width: 10),
        Text(text, style: _t(14, FontWeight.w600, p.inkSoft)),
      ]),
    );
  }
}

Widget _rematchAGuest() => const _Result(
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        _WaitLine('Waiting for Hana to call a rematch…'),
        SizedBox(height: 10),
        _Btn(Icons.logout_rounded, 'Leave room', _Kind.plain),
      ]),
    );

/// The real room screen after the host called the rematch, plus a toast.
class _RoomAfter extends StatelessWidget {
  final MemoryOnlineBackend backend;
  final Room room;
  const _RoomAfter(this.backend, this.room);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(children: [
      Positioned.fill(
          child: Padding(
              padding: const EdgeInsets.only(top: 24),
              child: RoomLobbyScreen(backend: backend, code: room.code))),
      Positioned(
        left: 0,
        right: 0,
        top: 24 + 56,
        height: 108,
        child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
      ),
      Positioned(
        left: 20,
        right: 20,
        top: 24 + 56 + 14,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: _red.withValues(alpha: 0.5), width: 1.5),
            boxShadow: kSoftShadow,
          ),
          child: Row(children: [
            const Icon(Icons.emoji_events_rounded, color: _red, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Round 2', style: _t(15, FontWeight.w800, p.ink)),
                    Text('Hana won round 1. Change colours or bots, then start.',
                        style: _t(12, FontWeight.w500, p.inkSoft)),
                  ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}

Widget _rematchBHost() => const _Result(
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        _ReadyRow(gusReady: true, hanaReady: true),
        SizedBox(height: 10),
        _Btn(Icons.play_arrow_rounded, 'Start round 2', _Kind.primary),
        SizedBox(height: 6),
        _Note('Same room, straight onto a new board'),
        SizedBox(height: 4),
        _Btn(Icons.logout_rounded, 'Close room', _Kind.plain),
      ]),
    );

Widget _rematchBGuest() => const _Result(
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        _ReadyRow(gusReady: false, hanaReady: true),
        SizedBox(height: 10),
        _Btn(Icons.refresh_rounded, 'Play again', _Kind.primary,
            accent: AppColors.playerGreen),
        SizedBox(height: 6),
        _Note('Hana starts round 2 when everyone is in'),
        SizedBox(height: 4),
        _Btn(Icons.logout_rounded, 'Leave room', _Kind.plain),
      ]),
    );

// ---------------------------------------------------------------------------
// Emote stand-ins
// ---------------------------------------------------------------------------

/// Finds the real widgets' rects after layout and hands them to [overlay].
class _Locate extends StatefulWidget {
  final Widget screen;
  final Widget Function(BuildContext, Map<String, Rect>) overlay;
  const _Locate({required this.screen, required this.overlay});

  @override
  State<_Locate> createState() => _LocateState();
}

class _LocateState extends State<_Locate> {
  final _key = GlobalKey();
  late final Widget _screen = widget.screen;
  Map<String, Rect>? _rects;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _find());
  }

  void _find() {
    final root = _key.currentContext! as Element;
    final box = root.findRenderObject()! as RenderBox;
    final found = <String, Rect>{};
    void visit(Element e) {
      final k = e.widget.key;
      String? name;
      if (k is ValueKey<String> &&
          (k.value.startsWith('ludo-card-') || k.value == 'game-header-help')) {
        name = k.value;
      } else if (e.widget.runtimeType.toString() == 'LudoBoard') {
        name = 'board';
      }
      if (name != null && !found.containsKey(name)) {
        final r = e.renderObject;
        if (r is RenderBox && r.hasSize) {
          found[name] = r.localToGlobal(Offset.zero, ancestor: box) & r.size;
        }
      }
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
    setState(() => _rects = found);
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        KeyedSubtree(key: _key, child: _screen),
        if (_rects case final r?) widget.overlay(context, r),
      ]);
}

/// The smiley that opens the tray.
class _EmoteButton extends StatelessWidget {
  final double size;
  final bool open;
  const _EmoteButton({this.size = 34, this.open = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: open ? _red : p.surface,
        shape: BoxShape.circle,
        border: Border.all(color: open ? _red : p.surfaceLine, width: 1.5),
        boxShadow: kSoftShadow,
      ),
      child: Icon(open ? Icons.close_rounded : Icons.add_reaction_outlined,
          size: size * 0.56, color: open ? Colors.white : p.inkSoft),
    );
  }
}

class _EmojiKey extends StatelessWidget {
  final String e;
  final double size;
  const _EmojiKey(this.e, {this.size = 30});

  @override
  Widget build(BuildContext context) => Container(
        width: size + 14,
        height: size + 14,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.palette.paperDeep.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(e, style: _e(size * 0.86)),
      );
}

class _WordKey extends StatelessWidget {
  final String w;
  const _WordKey(this.w);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.paperDeep.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(w, style: _t(14, FontWeight.w700, p.ink)),
    );
  }
}

/// The picker: a row of emoji and a few phrases (the mixed set).
class _Tray extends StatelessWidget {
  static const double width = 318;
  const _Tray();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: p.surfaceLine),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final e in _emoji) _EmojiKey(e)],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [for (final w in _mixedWords) _WordKey(w)],
        ),
      ]),
    );
  }
}

/// A speech bubble whose tail points down-left (toward a card below it) or
/// up-left (toward a card above it).
class _Bubble extends StatelessWidget {
  final Widget child;
  final bool tailUp;
  static const Color edge = AppColors.playerGreen;
  const _Bubble({required this.child, this.tailUp = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CustomPaint(
      painter: _BubblePainter(p.surface, edge, tailUp),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, tailUp ? 16 : 8, 12, tailUp ? 8 : 16),
        child: child,
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final Color fill;
  final Color edge;
  final bool tailUp;
  _BubblePainter(this.fill, this.edge, this.tailUp);

  @override
  void paint(Canvas canvas, Size size) {
    const tail = 8.0;
    final body = tailUp
        ? Rect.fromLTRB(0, tail, size.width, size.height)
        : Rect.fromLTRB(0, 0, size.width, size.height - tail);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(16)));
    const x = 18.0;
    if (tailUp) {
      path.addPolygon(
          [const Offset(x, tail + 1), const Offset(x + 2, 0), const Offset(x + 14, tail + 1)],
          true);
    } else {
      path.addPolygon([
        Offset(x, size.height - tail - 1),
        Offset(x + 2, size.height),
        Offset(x + 14, size.height - tail - 1)
      ], true);
    }
    canvas.drawShadow(path, Colors.black, 4, false);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = edge);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// The card on [r] whose centre is nearest [corner] of the screen.
Rect _cardAt(Map<String, Rect> r, Alignment corner, Size screen) {
  final target = corner.alongSize(screen);
  Rect? best;
  for (final e in r.entries) {
    if (!e.key.startsWith('ludo-card-') ||
        !['red', 'green', 'yellow', 'blue'].any((c) => e.key.endsWith(c))) {
      continue;
    }
    if (best == null ||
        (e.value.center - target).distance < (best.center - target).distance) {
      best = e.value;
    }
  }
  return best!;
}

enum _EmoteOpt { button, tray, header, bubble, float }

const _emoteTitle = {
  _EmoteOpt.button: '1 · In play: a button on your card',
  _EmoteOpt.tray: 'A · Tray opens from your card',
  _EmoteOpt.header: 'B · Button in the header',
  _EmoteOpt.bubble: 'Shown as · a bubble on their card',
  _EmoteOpt.float: 'Shown as · floats up over their yard',
};

const _emoteSub = {
  _EmoteOpt.button: 'small smiley on the corner of your own card',
  _EmoteOpt.tray: '6 emoji + 4 phrases; one tap sends and closes',
  _EmoteOpt.header: 'beside How to play; the same set drops down',
  _EmoteOpt.bubble: "Gus sent a laugh: sits on his card ~2.5 s, then fades",
  _EmoteOpt.float: 'big and brief over the board, no bubble',
};

Widget _emoteOverlay(_EmoteOpt opt, BuildContext context, Map<String, Rect> r) {
  final me = _cardAt(r, Alignment.bottomLeft, _phone);
  final gus = _cardAt(r, Alignment.topLeft, _phone);
  final board = r['board'];
  final help = r['game-header-help'];
  final button = Positioned(
    left: me.right - 22,
    top: me.top - 12,
    child: _EmoteButton(open: opt == _EmoteOpt.tray),
  );
  switch (opt) {
    case _EmoteOpt.button:
      return Stack(children: [button]);
    case _EmoteOpt.tray:
      return Stack(children: [
        Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.12))),
        Positioned(left: 21, bottom: _phone.height - me.top + 28, child: const _Tray()),
        button,
      ]);
    case _EmoteOpt.header:
      final h = help!;
      return Stack(children: [
        Positioned.fill(
            top: h.bottom + 4,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.12))),
        Positioned(
          left: h.left - h.width,
          top: h.top,
          width: h.width,
          height: h.height,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: _red.withValues(alpha: 0.14), shape: BoxShape.circle),
              child: const Icon(Icons.add_reaction_outlined,
                  size: 22, color: _red),
            ),
          ),
        ),
        Positioned(
            left: 21, top: h.bottom + 8, child: const _Tray()),
      ]);
    case _EmoteOpt.bubble:
      final above = gus.top > 140;
      return Stack(children: [
        button,
        Positioned(
          left: gus.left + 6,
          top: above ? null : gus.bottom - 6,
          bottom: above ? _phone.height - gus.top + 4 : null,
          child: _Bubble(
              tailUp: !above, child: Text('😂', style: _e(34))),
        ),
      ]);
    case _EmoteOpt.float:
      // Gus's yard: the board quadrant nearest his card.
      final b = board!;
      final q = b.width / 2;
      final left = (gus.center.dx < b.center.dx) ? b.left : b.left + q;
      final top = (gus.center.dy < b.center.dy) ? b.top : b.top + q;
      final c = Offset(left + q / 2, top + q / 2);
      return Stack(children: [
        button,
        for (final (dy, a, s) in [(64.0, 0.12, 40.0), (34.0, 0.3, 50.0)])
          Positioned(
            left: c.dx - s / 2 - 6,
            top: c.dy - s / 2 - dy - 10,
            child: Opacity(opacity: a, child: Text('😂', style: _e(s))),
          ),
        Positioned(
          left: c.dx - 36,
          top: c.dy - 46,
          child: Text('😂', style: _e(64)),
        ),
      ]);
  }
}


// ---------------------------------------------------------------------------
// Round 2 (user, 2026-12-18): the button away from the die
// ---------------------------------------------------------------------------

enum _Place { header, bottom, avatar, side }

const _placeTitle = {
  _Place.header: 'B · In the header',
  _Place.bottom: 'C · Bottom centre, under the cards',
  _Place.avatar: "D · On your card's name side",
  _Place.side: 'E · On the board frame, top edge',
};

const _placeSub = {
  _Place.header: 'beside How to play; tray drops down from the top',
  _Place.bottom: 'its own spot below everything; tray opens upward',
  _Place.avatar: 'far end of the card from the die (left corner)',
  _Place.side: 'centre of the board\'s top edge; tray drops over the board',
};

Widget _placeOverlay(_Place opt, bool open, Map<String, Rect> r) {
  final me = _cardAt(r, Alignment.bottomLeft, _phone);
  final board = r['board']!;
  final help = r['game-header-help']!;
  final dim = Positioned.fill(
      child: ColoredBox(color: Colors.black.withValues(alpha: 0.12)));
  const trayW = 318.0;
  const trayLeft = (360 - trayW) / 2;
  switch (opt) {
    case _Place.header:
      return Stack(children: [
        if (open) dim,
        Positioned(
          left: help.left - help.width,
          top: help.top,
          width: help.width,
          height: help.height,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: _red.withValues(alpha: open ? 0.22 : 0.0),
                  shape: BoxShape.circle),
              child: Builder(
                  builder: (c) => Icon(Icons.add_reaction_outlined,
                      size: 22, color: open ? _red : c.palette.inkSoft)),
            ),
          ),
        ),
        if (open)
          Positioned(left: trayLeft, top: help.bottom + 8, child: const _Tray()),
      ]);
    case _Place.bottom:
      const size = 40.0;
      final y = _phone.height - _pad.bottom - size - 4;
      return Stack(children: [
        if (open) dim,
        Positioned(
            left: (_phone.width - size) / 2,
            top: y,
            child: _EmoteButton(size: size, open: open)),
        if (open)
          Positioned(
              left: trayLeft,
              bottom: _phone.height - y + 10,
              child: const _Tray()),
      ]);
    case _Place.avatar:
      return Stack(children: [
        if (open) dim,
        Positioned(
            left: me.left - 8,
            top: me.top - 14,
            child: _EmoteButton(size: 32, open: open)),
        if (open)
          Positioned(
              left: trayLeft,
              bottom: _phone.height - me.top + 26,
              child: const _Tray()),
      ]);
    case _Place.side:
      const size = 34.0;
      return Stack(children: [
        if (open) dim,
        Positioned(
            left: board.center.dx - size / 2,
            top: board.top - size / 2 - 2,
            child: _EmoteButton(size: size, open: open)),
        if (open)
          Positioned(
              left: trayLeft, top: board.top + 22, child: const _Tray()),
      ]);
  }
}

// ---------------------------------------------------------------------------
// Emote set close-ups
// ---------------------------------------------------------------------------

class _SetCard extends StatelessWidget {
  final String title;
  final String sub;
  final List<Widget> rows;
  const _SetCard(this.title, this.sub, this.rows);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    return SizedBox(
      width: 360,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: _t(16, FontWeight.w800, ink)),
        const SizedBox(height: 2),
        Text(sub, style: _t(12, FontWeight.w500, ink)),
        const SizedBox(height: 10),
        Container(
          width: 360,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: context.palette.surfaceLine),
          ),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              rows[i],
            ]
          ]),
        ),
      ]),
    );
  }
}

Widget _sets() => Builder(builder: (context) {
      Widget emojiRow(List<String> es) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final e in es) _EmojiKey(e, size: 28)]);
      Widget words(List<String> ws) => Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [for (final w in ws) _WordKey(w)]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _SetCard('Set 1 · Emoji only', 'reads in any language; 8 faces',
            [emojiRow(_emoji.sublist(0, 4) + _emojiMore.sublist(0, 1)),
             emojiRow(_emoji.sublist(4) + _emojiMore.sublist(1) + ['👋'])]),
        const SizedBox(width: 24),
        _SetCard('Set 2 · Words only', 'clear meaning, English only',
            [words(_words)]),
        const SizedBox(width: 24),
        _SetCard('Set 3 · Mixed (drawn above)', '6 emoji + 4 phrases',
            [emojiRow(_emoji), words(_mixedWords)]),
      ]);
    });

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

class _Phone {
  final String title;
  final String sub;
  final Widget child;
  const _Phone(this.title, this.sub, this.child);
}

class _Sheet extends StatelessWidget {
  final String heading;
  final Brightness brightness;
  final List<_Phone> phones;
  final Widget? footer;
  const _Sheet(this.heading, this.brightness, this.phones, {this.footer});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    return Material(
      color: const Color(0xFFEDE8DF),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: _t(20, FontWeight.w900, ink)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final ph in phones)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: SizedBox(
                      width: _phone.width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ph.title, style: _t(16, FontWeight.w800, ink)),
                          const SizedBox(height: 2),
                          SizedBox(
                            height: 32,
                            child: Text(ph.sub,
                                style: _t(12, FontWeight.w500, ink)),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: SizedBox.fromSize(
                              size: _phone,
                              child: MediaQuery(
                                data: const MediaQueryData(
                                    size: _phone,
                                    padding: _pad,
                                    viewPadding: _pad),
                                child: Theme(
                                  data: AppTheme.build(brightness),
                                  child: ph.child,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (footer != null) ...[
              const SizedBox(height: 28),
              Theme(data: AppTheme.build(brightness), child: footer!),
            ],
          ],
        ),
      ),
    );
  }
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
  Future<ByteData> read(String path) async =>
      ByteData.view((await File(path).readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI']) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('${dir.path}/roboto-$w.ttf'));
    }
    await roboto.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('${dir.path}/materialicons-regular.otf')))
      .load();
  const emoji = 'C:/Windows/Fonts/seguiemj.ttf';
  if (File(emoji).existsSync()) {
    await (FontLoader('Emoji')..addFont(read(emoji))).load();
  }
}

String get _out => '${Directory.current.path}/screenshots/mockups/f5';

Future<void> _capture(WidgetTester tester, String name, Widget sheet,
    {required int phones, double extra = 0}) async {
  debugDisableShadows = false;
  try {
    final surface =
        Size(phones * (_phone.width + 24) + 40, _phone.height + 150 + extra);
    tester.view.physicalSize = surface * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(SettingsScope(
      settings: SettingsController(),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: sheet,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$_out/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    print('$name → $_out/$name.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final b in Brightness.values) {
    testWidgets('rematch ${b.name}', (t) async {
      final (backend, room) = await _room(t);
      await _capture(
        t,
        'rematch_${b.name}',
        _Sheet('F5 · Online rematch, Ludo (${b.name})', b, [
          _Phone('Now', 'online result: no Rematch, only Back to menu',
              _rematchNow()),
          _Phone('A · host', 'Rematch sends every phone back to the room',
              _rematchAHost(room.code)),
          _Phone('A · guest', 'waits for the host; Leave gives up the seat',
              _rematchAGuest()),
          _Phone('A · then: the same room', 'seats, bots and code kept; '
              'colours/bots can change; host taps Start', _RoomAfter(backend, room)),
          _Phone('B · host', 'everyone taps Play again; host starts round 2 '
              'straight onto a new board', _rematchBHost()),
          _Phone('B · guest', 'Gus has not tapped yet; anyone who leaves '
              'sits out round 2', _rematchBGuest()),
        ]),
        phones: 6,
      );
    });

    testWidgets('placement ${b.name}', (t) async {
      final phones = <_Phone>[];
      for (final o in _Place.values) {
        for (final open in [false, true]) {
          final (backend, room) = await _room(t, start: true, bots: 2);
          phones.add(_Phone(
            open ? '${_placeTitle[o]!} · open' : _placeTitle[o]!,
            open ? 'tap: the tray opens; one tap sends and closes' : _placeSub[o]!,
            _Locate(
              screen: _onlineLudo(backend, room),
              overlay: (c, r) => _placeOverlay(o, open, r),
            ),
          ));
        }
      }
      await _capture(
        t,
        'placement_${b.name}',
        _Sheet('F5 · Emote button away from the die, 4-player online Ludo '
            '(${b.name})', b, phones),
        phones: phones.length,
      );
    });

    testWidgets('emotes ${b.name}', (t) async {
      final phones = <_Phone>[];
      for (final o in _EmoteOpt.values) {
        final (backend, room) = await _room(t, start: true);
        phones.add(_Phone(
          _emoteTitle[o]!,
          _emoteSub[o]!,
          _Locate(
            screen: _onlineLudo(backend, room),
            overlay: (c, r) => _emoteOverlay(o, c, r),
          ),
        ));
      }
      await _capture(
        t,
        'emotes_${b.name}',
        _Sheet('F5 · Quick emotes, online Ludo (${b.name})', b, phones,
            footer: _sets()),
        phones: phones.length,
        extra: 240,
      );
    });
  }
}
