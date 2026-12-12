// Ludo screen layout: what to do with the empty bands above and below the
// board on a tall phone.
//
//   flutter test tool/screenshots/mockup_layout_test.dart
//
// Mockup only (nothing in lib/ changes). The board, die and ad slot are the
// real widgets; the cards and chrome are mock copies so each option can
// stretch / move them freely. Output: screenshots/mockups/layout/
//
//   layout_800.png   five phones at 360×800 (the store screenshots' size)
//   layout_915.png   the same at 412×915 (a Pixel-sized phone, more slack)
//   cards_zoom.png   the tall card close up, today vs the two richer looks
//
// Today ..... the real LudoScreen as it is.
// A ......... Pinned + tall cards: stack hangs under the ad, cards grow to
//             use the slack and show more (tokens home, captures, status).
// B ......... Slim header + dock: the app bar becomes a thin row, cards
//             tall, a bottom tray carries the last event and the actions.
// C ......... Ad at the bottom: header + cards + board packed at the top,
//             event line, ad anchored at the foot.
// D ......... B on a patterned table: same as B with a faint themed
//             backdrop so leftover space reads as the table, not a gap.
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/ad_banner_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

LudoGame _midGame() {
  final game = LudoGame(_players4);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54; // home stretch
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.currentPlayerIndex = 0;
  game.lastRoll = 4;
  return game;
}

ThemeData _classic() {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(Brightness.light,
      skin: item.skinFor(Brightness.light),
      tokens: item.tokenSkin,
      dice: item.diceSkin);
}

/// A seat in the mock: colour, name, bot, tokens home / out, captures made.
class _Seat {
  final LudoColor color;
  final Color tint;
  final String name;
  final bool bot;
  final int home;
  final int out;
  final int captures;
  const _Seat(this.color, this.tint, this.name,
      {this.bot = false,
      required this.home,
      required this.out,
      required this.captures});
}

const _seats = {
  LudoColor.red: _Seat(LudoColor.red, AppColors.playerRed, 'Asha',
      home: 1, out: 2, captures: 2),
  LudoColor.green: _Seat(LudoColor.green, AppColors.playerGreen, 'Ben',
      home: 0, out: 2, captures: 1),
  LudoColor.blue: _Seat(LudoColor.blue, AppColors.playerBlue, 'Bot 4',
      bot: true, home: 0, out: 2, captures: 0),
  LudoColor.yellow: _Seat(LudoColor.yellow, AppColors.playerAmber, 'Chen',
      home: 0, out: 1, captures: 1),
};

// ---------------------------------------------------------------------------
// Options
// ---------------------------------------------------------------------------

enum _Opt { today, pinned, dock, adBottom, table }

const _title = {
  _Opt.today: 'Today',
  _Opt.pinned: 'A · Pinned + tall cards',
  _Opt.dock: 'B · Slim header + dock',
  _Opt.adBottom: 'C · Ad at the bottom',
  _Opt.table: 'D · B on a patterned table',
};
const _sub = {
  _Opt.today: 'stack centred in the slack: a band above and below',
  _Opt.pinned: 'hangs under the ad; cards grow to use the room',
  _Opt.dock: 'thin title row; tray with last event + actions',
  _Opt.adBottom: 'board right under the title; ad anchored at the foot',
  _Opt.table: 'faint themed backdrop so space reads as the table',
};

/// How much a card may grow past today's 68, per option, given the slack.
double _cardHeight(_Opt o, double slack) {
  switch (o) {
    case _Opt.today:
      return 68;
    case _Opt.pinned:
      return (68 + slack / 2).clamp(68, 108);
    case _Opt.dock:
    case _Opt.table:
      return (68 + slack / 2).clamp(68, 96);
    case _Opt.adBottom:
      return (68 + slack / 2).clamp(68, 100);
  }
}

// ---------------------------------------------------------------------------
// Mock screen
// ---------------------------------------------------------------------------

class _MockScreen extends StatelessWidget {
  final _Opt opt;
  const _MockScreen(this.opt);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final slim = opt != _Opt.pinned;
    final adTop = opt != _Opt.adBottom;
    final dock = opt == _Opt.dock || opt == _Opt.table;

    Widget body = LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final side = box.maxWidth - 24;
      // Height the stack needs with today's cards; the rest is slack.
      final need = side + 2 * 68 + 2 * gap + 6 + (opt == _Opt.adBottom ? 34 : 0);
      final slack = math.max(0.0, box.maxHeight - need);
      final cardH = _cardHeight(opt, slack);
      final rich = cardH >= 84;
      final board = SizedBox.square(
        dimension: math.min(side, box.maxHeight - 2 * cardH - 2 * gap - 6),
        child: LudoBoard(
            game: _midGame(), onTokenTap: (_) {}, activeColor: LudoColor.red),
      );
      Widget row(LudoColor l, LudoColor r) => SizedBox(
            height: cardH,
            child: Row(children: [
              Expanded(
                  flex: l == LudoColor.red ? 3 : 2,
                  child: _Card(_seats[l]!,
                      active: l == LudoColor.red,
                      dieOnRight: true,
                      rich: rich)),
              const SizedBox(width: 10),
              Expanded(
                  flex: 2,
                  child: _Card(_seats[r]!,
                      active: false, dieOnRight: false, rich: rich)),
            ]),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row(LudoColor.red, LudoColor.green),
            const SizedBox(height: gap),
            board,
            const SizedBox(height: gap),
            row(LudoColor.blue, LudoColor.yellow),
            if (opt == _Opt.adBottom) ...[
              const SizedBox(height: 8),
              const _EventLine(),
            ],
          ],
        ),
      );
    });

    final children = <Widget>[
      if (slim) const _SlimHeader() else const _AppBar(),
      if (adTop) const AdBannerSlot(),
      Expanded(child: Align(alignment: Alignment.topCenter, child: body)),
      if (opt == _Opt.adBottom) ...[
        const AdBannerSlot(),
        const SizedBox(height: 8),
      ],
      if (dock) const _Dock(),
    ];

    Widget page = Column(children: children);
    if (opt == _Opt.table) {
      page = Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _TablePainter(palette)),
        page,
      ]);
    }
    return Scaffold(
      backgroundColor: opt == _Opt.table ? Colors.transparent : palette.paper,
      body: SafeArea(bottom: !dock, child: page),
    );
  }
}

/// Today's Material app bar, for option A (kept as is).
class _AppBar extends StatelessWidget {
  const _AppBar();
  @override
  Widget build(BuildContext context) => AppBar(
      title: const Text('Ludo'),
      leading: const BackButton(),
      automaticallyImplyLeading: false);
}

/// A thin title row: back, "Ludo", sound + help. 40 tall instead of 56.
class _SlimHeader extends StatelessWidget {
  const _SlimHeader();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      height: 40,
      child: Row(children: [
        IconButton(
            onPressed: () {},
            icon: Icon(Icons.arrow_back_rounded, color: palette.ink, size: 22),
            visualDensity: VisualDensity.compact),
        Expanded(
          child: Text('Ludo',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                  letterSpacing: 0.3)),
        ),
        IconButton(
            onPressed: () {},
            icon:
                Icon(Icons.volume_up_rounded, color: palette.inkSoft, size: 20),
            visualDensity: VisualDensity.compact),
        IconButton(
            onPressed: () {},
            icon: Icon(Icons.help_outline_rounded,
                color: palette.inkSoft, size: 20),
            visualDensity: VisualDensity.compact),
      ]),
    );
  }
}

/// "Asha rolled a 4 · moved a token 4 steps": the last thing that happened.
class _EventLine extends StatelessWidget {
  final bool pad;
  final bool centered;
  const _EventLine({this.pad = true, this.centered = true});
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, pad ? 6 : 0, 16, pad ? 6 : 0),
      child: Row(
          mainAxisAlignment:
              centered ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: AppColors.playerRed),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 12.5,
                      color: palette.inkSoft,
                      fontWeight: FontWeight.w600),
                  children: [
                    TextSpan(
                        text: 'Asha',
                        style: TextStyle(
                            color: palette.ink, fontWeight: FontWeight.w800)),
                    const TextSpan(text: ' rolled a 4 · moved 4 steps'),
                  ],
                ),
              ),
            ),
          ]),
    );
  }
}

/// The bottom tray: last event on the left, actions on the right.
class _Dock extends StatelessWidget {
  const _Dock();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget action(IconData icon, String label) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: palette.inkSoft),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontFamily: AppTextStyles.fontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: palette.inkSoft)),
          ],
        );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: palette.surfaceLine),
          left: BorderSide(color: palette.surfaceLine),
          right: BorderSide(color: palette.surfaceLine),
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1A3A342B), blurRadius: 20, offset: Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('LAST MOVE',
                      style: TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 9.5,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800,
                          color: palette.inkSoft.withValues(alpha: 0.7))),
                  const SizedBox(height: 3),
                  const _EventLine(pad: false, centered: false),
                ],
              ),
            ),
            const SizedBox(width: 8),
            action(Icons.volume_up_rounded, 'Sound'),
            const SizedBox(width: 14),
            action(Icons.help_outline_rounded, 'Rules'),
            const SizedBox(width: 14),
            action(Icons.logout_rounded, 'Exit'),
          ]),
        ),
      ),
    );
  }
}

/// A faint table pattern: soft radial glow + a sparse diamond lattice in the
/// paper's deeper tone.
class _TablePainter extends CustomPainter {
  final AppPalette palette;
  _TablePainter(this.palette);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.1),
            radius: 1.1,
            colors: [palette.paper, palette.paperDeep],
          ).createShader(rect));
    final line = Paint()
      ..color = palette.ink.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    const step = 28.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    final dot = Paint()..color = palette.ink.withValues(alpha: 0.06);
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.2, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) => false;
}

// ---------------------------------------------------------------------------
// Mock card: today's look, able to grow. With room ([rich]) it adds a row of
// four token slots (home / out / in yard) and a captures count.
// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  final _Seat seat;
  final bool active;
  final bool dieOnRight;
  final bool rich;
  const _Card(this.seat,
      {required this.active, required this.dieOnRight, required this.rich});

  static Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final c = seat.tint;
    final avatarSize = rich ? 44.0 : 38.0;
    final avatar = Container(
      width: avatarSize,
      height: avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light(c, 0.15), _deep(c, 0.15)]),
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: seat.bot
          ? const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 20)
          : Text(seat.name.characters.first,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17)),
    );

    final align =
        dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final textAlign = dieOnRight ? TextAlign.left : TextAlign.right;

    Widget dots() => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                width: 9,
                height: 9,
                margin: EdgeInsets.only(
                    right: dieOnRight ? 3 : 0, left: dieOnRight ? 0 : 3),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < seat.home ? c : c.withValues(alpha: 0.18)),
              ),
          ],
        );

    // Rich row: 4 token slots (filled = home, ring = out, faint = yard) and
    // a small captures tag.
    Widget slots() {
      final items = <Widget>[];
      for (var i = 0; i < 4; i++) {
        final home = i < seat.home;
        final out = !home && i < seat.home + seat.out;
        items.add(Container(
          width: 13,
          height: 13,
          margin: const EdgeInsets.only(right: 3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: home ? c : (out ? c.withValues(alpha: 0.22) : null),
            border: Border.all(
                color: out || home ? c : c.withValues(alpha: 0.35),
                width: out ? 1.8 : 1.2),
          ),
          child: home
              ? const Icon(Icons.check_rounded, size: 9, color: Colors.white)
              : null,
        ));
      }
      final tag = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: palette.ink.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: 11, color: palette.inkSoft),
          Text('${seat.captures}',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: palette.inkSoft)),
        ]),
      );
      final row = [...items, const SizedBox(width: 4), tag];
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: dieOnRight ? Alignment.centerLeft : Alignment.centerRight,
        child: Row(
            mainAxisSize: MainAxisSize.min,
            children: dieOnRight ? row : row.reversed.toList()),
      );
    }

    final info = Expanded(
      child: Column(
        crossAxisAlignment: align,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(seat.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: rich ? 16 : 15,
                  color: palette.ink)),
          SizedBox(height: rich ? 5 : 4),
          if (active)
            Text('Your roll',
                textAlign: textAlign,
                style: TextStyle(
                    fontSize: rich ? 12.5 : 11.5,
                    fontWeight: FontWeight.w700,
                    color: _deep(c, 0.3)))
          else if (!rich)
            FittedBox(fit: BoxFit.scaleDown, child: dots()),
          if (rich) ...[
            const SizedBox(height: 6),
            slots(),
          ],
        ],
      ),
    );

    final dieSize = rich ? 46.0 : 38.0;
    final die = active
        ? SizedBox(
            width: dieSize + 14,
            height: dieSize + 14,
            child: Center(
              child: DiceWidget(
                  value: 4,
                  onRoll: () {},
                  accent: c,
                  size: dieSize,
                  showTimerRing: false,
                  showHint: false),
            ),
          )
        : null;

    final children = <Widget>[
      avatar,
      const SizedBox(width: 10),
      info,
      if (die != null) die,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? Color.lerp(palette.surface, c, 0.14) : palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: active
            ? Border.all(color: c, width: 2.5)
            : Border.all(color: palette.surfaceLine),
        boxShadow: [
          BoxShadow(
              color:
                  active ? c.withValues(alpha: 0.35) : const Color(0x143A342B),
              blurRadius: active ? 16 : 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Opacity(
        opacity: active ? 1 : 0.85,
        child:
            Row(children: dieOnRight ? children : children.reversed.toList()),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet helpers (as in the other mockup tests)
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const _ink = Color(0xFF222222);
const _soft = Color(0xFF666666);

class _Panel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Size size;
  final Widget child;
  final double scale;
  final double width;
  const _Panel(this.title, this.subtitle, this.size, this.child,
      {this.scale = 1, required this.width});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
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
        Container(
          decoration:
              BoxDecoration(border: Border.all(color: const Color(0xFF999999))),
          width: size.width * scale,
          height: size.height * scale,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: SizedBox.fromSize(
                  size: size,
                  child: MediaQuery(
                    data: MediaQueryData(
                        size: size,
                        devicePixelRatio: _dpr,
                        padding: const EdgeInsets.only(top: 24),
                        viewPadding: const EdgeInsets.only(top: 24)),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Sheet extends StatelessWidget {
  final String heading;
  final List<Widget> panels;
  final int columns;
  const _Sheet(this.heading, this.panels, {required this.columns});
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < panels.length; i += columns) {
      rows.add(Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in panels.skip(i).take(columns))
            Padding(padding: const EdgeInsets.all(10), child: p),
        ],
      ));
    }
    return Material(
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
              ...rows,
            ],
          ),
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

void _surface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey key, Widget home) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _classic(),
        home: home,
      ),
    );

Future<void> _snap(GlobalKey key, String path, {double ratio = 1.5}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: ratio);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

String get _out => '${Directory.current.path}/screenshots/mockups/layout';

Future<void> _still(WidgetTester tester, Size surface, Widget sheet,
    String name) async {
  debugDisableShadows = false;
  try {
    _surface(tester, surface);
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, sheet));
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

  for (final phone in const [Size(360, 800), Size(412, 915)]) {
    final tag = phone.height.toInt();
    testWidgets('layout $tag', (tester) async {
      final panelW = phone.width + 30;
      await _still(
        tester,
        Size(5 * (panelW + 20) + 30, phone.height + 120),
        _Sheet(
          'Ludo screen · using the empty bands (${phone.width.toInt()}×$tag)',
          [
            for (final o in _Opt.values)
              _Panel(
                _title[o]!,
                _sub[o]!,
                phone,
                o == _Opt.today
                    ? LudoScreen(players: _players4, existingGame: _midGame())
                    : _MockScreen(o),
                width: panelW,
              ),
          ],
          columns: 5,
        ),
        'layout_$tag',
      );
    });
  }

  testWidgets('cards zoom', (tester) async {
    Widget pair(double h, bool rich) => SizedBox(
          width: 336,
          height: h,
          child: Row(children: [
            Expanded(
                flex: 3,
                child: _Card(_seats[LudoColor.red]!,
                    active: true, dieOnRight: true, rich: rich)),
            const SizedBox(width: 10),
            Expanded(
                flex: 2,
                child: _Card(_seats[LudoColor.green]!,
                    active: false, dieOnRight: false, rich: rich)),
          ]),
        );
    await _still(
      tester,
      const Size(3 * (360 * 2 + 50) + 40, 380),
      _Sheet('Cards close up (×2)', [
        _Panel('Today', '68 tall: name + home dots', const Size(360, 92),
            Material(color: const Color(0xFFF6F3EA), child: Center(child: pair(68, false))),
            scale: 2, width: 360 * 2 + 30),
        _Panel('Tall, B/C/D', '~88: name, status, 4 token slots + captures',
            const Size(360, 112),
            Material(color: const Color(0xFFF6F3EA), child: Center(child: pair(88, true))),
            scale: 2, width: 360 * 2 + 30),
        _Panel('Tallest, A', '~104 on a tall phone', const Size(360, 128),
            Material(color: const Color(0xFFF6F3EA), child: Center(child: pair(104, true))),
            scale: 2, width: 360 * 2 + 30),
      ], columns: 3),
      'cards_zoom',
    );
  });
}
