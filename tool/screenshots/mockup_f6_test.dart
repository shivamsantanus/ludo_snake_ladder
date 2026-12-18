// Review renders: the landscape layout (F6).
//
//   flutter test tool/screenshots/mockup_f6_test.dart
//
// Mockup only. "Now" is the real LudoScreen / SnakeLadderScreen on a phone
// turned sideways. A, B and C are stand-in layouts put together from the
// real parts (board, player cards, header, die, ad slot), so the options can
// be compared without touching lib/.
//
// Now  the real screen (was the portrait column; A2 since F6 was built)
// A    board in the middle, two cards each side beside their yards; the ad
//      moves into the header strip
// B    board on the left at full height; header, ad and the four cards in a
//      2×2 grid on the right
// C    board on the left; a compact status row per player and one big die
//      on the right
//
// → screenshots/mockups/f6/{ludo,snakes}_{light,dark}.png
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
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/ad_banner_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_header.dart';

/// A 360×800 phone turned sideways: status bar on top, gesture bar below.
const _phone = Size(800, 360);
const _pad = EdgeInsets.only(top: 24, bottom: 12);

enum _Opt { now, flank, grid, compact }

const _title = {
  _Opt.now: 'The real screen (A2 since F6 was built)',
  _Opt.flank: 'A · Board in the middle, two cards a side',
  _Opt.grid: 'B · Board left, header + ad + 2×2 cards right',
  _Opt.compact: 'C · Board left, compact player rows + one big die',
};

const _sub = {
  _Opt.now: 'before F6 the portrait column left the board a speck',
  _Opt.flank: 'cards stay beside their own yards; ad in the header strip',
  _Opt.grid: 'biggest board; cards keep their corners, rich size',
  _Opt.compact: 'biggest board; the deferred status row, die on its own',
};

const _players = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

// ---------------------------------------------------------------------------
// The two games, as parts the mock layouts can arrange
// ---------------------------------------------------------------------------

/// One line of option C's player list.
class _Line {
  final Player player;
  final Color color;
  final bool active;
  final String detail;

  /// Ludo: tokens home (0–4). Null for S&L, which shows [progress].
  final int? home;
  final double? progress;

  const _Line(this.player, this.color, this.active, this.detail,
      {this.home, this.progress});
}

class _Parts {
  final String title;
  final Widget Function() real;
  final Widget Function() board;

  /// The card for the seat at [corner], or null for an empty corner.
  final Widget? Function(Alignment corner, double height, Widget die) card;
  final List<_Line> lines;
  final Color activeColor;
  final String activeName;

  const _Parts({
    required this.title,
    required this.real,
    required this.board,
    required this.card,
    required this.lines,
    required this.activeColor,
    required this.activeName,
  });
}

LudoGame _ludoGame() {
  final game = LudoGame(_players);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54;
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.captures['p0'] = 2;
  game.captures['p3'] = 1;
  return game;
}

_Parts _ludo() {
  final game = _ludoGame();
  final view = LudoView.forMatch(_players, game.playerColors);
  Player? seated(LudoColor c) => [
        for (final p in _players)
          if (game.playerColors[p.id] == c) p,
      ].firstOrNull;
  final active = game.currentPlayer;
  return _Parts(
    title: 'Ludo',
    real: () => LudoScreen(players: _players, existingGame: _ludoGame()),
    board: () => LudoBoard(
      game: game,
      onTokenTap: (_) {},
      activeColor: game.currentColor,
      view: view,
    ),
    card: (corner, height, die) {
      final seat = view.seatAt(corner);
      final p = seated(seat);
      if (p == null) return null;
      final on = p.id == active.id;
      return LudoPlayerCard(
        name: p.name,
        isBot: p.isBot,
        color: view.colorOf(seat),
        active: on,
        dieOnRight: corner.x < 0,
        tokensHome: game.tokensHome(p.id),
        tokensInPlay: game.tokensInPlay(p.id),
        captures: game.captures[p.id] ?? 0,
        height: height,
        status: on ? 'Your roll' : null,
        die: on ? die : null,
      );
    },
    lines: [
      for (final p in _players)
        _Line(
          p,
          view.colorOf(game.playerColors[p.id]!),
          p.id == active.id,
          p.id == active.id
              ? 'Your roll'
              : '${game.tokensInPlay(p.id)} out · '
                  '${game.captures[p.id] ?? 0} caught',
          home: game.tokensHome(p.id),
        ),
    ],
    activeColor: view.colorOf(game.currentColor),
    activeName: active.name,
  );
}

SnakeLadderGame _snlGame() {
  final game = SnakeLadderGame(_players, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 81;
  return game;
}

_Parts _snakes() {
  final game = _snlGame();
  final active = game.turnManager.currentPlayer;
  // As the screen seats them: first player bottom-left, then clockwise.
  Player? seatAt(Alignment corner) => corner == Alignment.bottomLeft
      ? _players[0]
      : corner == Alignment.topLeft
          ? _players[1]
          : corner == Alignment.topRight
              ? _players[2]
              : _players[3];
  return _Parts(
    title: 'Snakes & Ladders',
    real: () => SnakeLadderScreen(players: _players, existingGame: _snlGame()),
    board: () => SnakeLadderBoardView(
      positions: game.positions,
      players: _players,
      snakes: game.snakes,
      ladders: game.ladders,
    ),
    card: (corner, height, die) {
      final p = seatAt(corner)!;
      final on = p.id == active.id;
      final square = game.positions[p.id] ?? 0;
      return LudoPlayerCard(
        name: p.name,
        isBot: p.isBot,
        color: p.color,
        active: on,
        dieOnRight: corner.x < 0,
        tokensHome: 0,
        height: height,
        status: on ? 'Your roll' : null,
        idleLine: square == 0 ? 'At start' : 'Square $square',
        richRow: _Progress(p.color, square / 100, fromLeft: corner.x < 0),
        die: on ? die : null,
      );
    },
    lines: [
      for (final p in _players)
        _Line(
          p,
          p.color,
          p.id == active.id,
          p.id == active.id
              ? 'Your roll · square ${game.positions[p.id]}'
              : 'Square ${game.positions[p.id]}',
          progress: (game.positions[p.id] ?? 0) / 100,
        ),
    ],
    activeColor: active.color,
    activeName: active.name,
  );
}

// ---------------------------------------------------------------------------
// Stand-ins
// ---------------------------------------------------------------------------

class _Progress extends StatelessWidget {
  final Color color;
  final double value;
  final bool fromLeft;
  const _Progress(this.color, this.value, {required this.fromLeft});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: 6,
          width: double.infinity,
          child: Stack(children: [
            Positioned.fill(
                child: ColoredBox(color: color.withValues(alpha: 0.18))),
            FractionallySizedBox(
              alignment:
                  fromLeft ? Alignment.centerLeft : Alignment.centerRight,
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ]),
        ),
      );
}

Widget _die(_Parts g, double size) => DiceWidget(
      value: 5,
      onRoll: () {},
      accent: g.activeColor,
      size: size,
      rollStyle: DiceRollStyle.toss,
      showTimerRing: false,
      showHint: false,
    );

/// The ad slot's placeholder at a fixed size.
Widget _ad(double width, double height) => SizedBox(
      width: width,
      child: AdBannerSlot(height: height),
    );

/// A: the header strip with the ad between title and icons.
class _AdHeader extends StatelessWidget {
  final String title;
  const _AdHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 58,
      child: Row(children: [
        IconButton(
          onPressed: () {},
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.arrow_back_rounded, color: p.ink, size: 22),
        ),
        Text(title,
            style: _t(18, FontWeight.w800, p.ink).copyWith(letterSpacing: 0.3)),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _ad(344, 50),
        ),
        const Spacer(),
        for (final i in [
          Icons.pause_rounded,
          Icons.help_outline_rounded,
          Icons.settings_rounded
        ])
          IconButton(
            onPressed: () {},
            visualDensity: VisualDensity.compact,
            icon: Icon(i, color: p.inkSoft, size: 22),
          ),
        const SizedBox(width: 2),
      ]),
    );
  }
}

Widget _header(_Parts g) =>
    GameHeader(title: g.title, onHelp: () {}, onPause: () {});

/// A: board in the middle at full height, two cards stacked each side.
class _Flank extends StatelessWidget {
  final _Parts g;

  /// The card's own height (the real card's 68–96), its width (null: the
  /// whole side column) and a scale drawn over that, for sizes the real
  /// card doesn't have yet.
  final double cardH;
  final double? cardW;
  final double scale;
  const _Flank(this.g,
      {this.cardH = LudoPlayerCard.maxHeight, this.cardW, this.scale = 1});

  @override
  Widget build(BuildContext context) {
    final die = _die(g, LudoPlayerCard.dieSizeFor(cardH));
    // Cards sit against the board, beside their own yards.
    Widget one(Alignment corner) {
      final card = g.card(corner, cardH, die);
      if (card == null) return SizedBox(height: cardH * scale);
      final inner = cardW == null ? card : SizedBox(width: cardW, child: card);
      if (scale == 1) {
        return Align(
            alignment: corner.x < 0 ? Alignment.centerRight : Alignment.centerLeft,
            child: inner);
      }
      return Align(
        alignment: corner.x < 0 ? Alignment.centerRight : Alignment.centerLeft,
        child: SizedBox(
          width: cardW! * scale,
          height: cardH * scale,
          child: FittedBox(child: inner),
        ),
      );
    }

    Widget side(Alignment top, Alignment bottom) => Expanded(
          child: Column(children: [
            one(top),
            const Spacer(),
            one(bottom),
          ]),
        );
    return Column(children: [
      _AdHeader(g.title),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: LayoutBuilder(builder: (context, box) {
            final s = box.maxHeight;
            return Row(children: [
              side(Alignment.topLeft, Alignment.bottomLeft),
              const SizedBox(width: 14),
              SizedBox.square(dimension: s, child: g.board()),
              const SizedBox(width: 14),
              side(Alignment.topRight, Alignment.bottomRight),
            ]);
          }),
        ),
      ),
    ]);
  }
}

/// B and C: the board on the left at full height, a panel on the right.
class _BoardLeft extends StatelessWidget {
  final _Parts g;
  final Widget Function(BuildContext context, double height) panel;
  const _BoardLeft(this.g, this.panel);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: LayoutBuilder(builder: (context, box) {
          final s = box.maxHeight;
          return Row(children: [
            SizedBox.square(dimension: s, child: g.board()),
            const SizedBox(width: 10),
            Expanded(
              child: Column(children: [
                _header(g),
                _ad(double.infinity, 50),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 8, 0),
                    child: LayoutBuilder(
                        builder: (context, b) => panel(context, b.maxHeight)),
                  ),
                ),
              ]),
            ),
          ]);
        }),
      );
}

Widget _grid(_Parts g) => _BoardLeft(g, (context, h) {
      const gap = 8.0;
      final cardH = math
          .min((h - gap) / 2, LudoPlayerCard.maxHeight)
          .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
          .toDouble();
      final die = _die(g, LudoPlayerCard.dieSizeFor(cardH));
      Widget row(Alignment l, Alignment r) => PlayerCardRow(
            left: g.card(l, cardH, die) ?? SizedBox(height: cardH),
            right: g.card(r, cardH, die) ?? SizedBox(height: cardH),
            leftFlex: 1,
            rightFlex: 1,
          );
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          row(Alignment.topLeft, Alignment.topRight),
          const SizedBox(height: gap),
          row(Alignment.bottomLeft, Alignment.bottomRight),
        ],
      );
    });

class _CompactRow extends StatelessWidget {
  final _Line line;
  final double height;
  const _CompactRow(this.line, this.height);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = line.color;
    final initial = line.player.name.characters.first.toUpperCase();
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: line.active ? c.withValues(alpha: 0.16) : p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: line.active ? c : p.surfaceLine,
          width: line.active ? 2 : 1,
        ),
      ),
      child: Row(children: [
        Container(
          width: height - 14,
          height: height - 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c,
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: line.player.isBot
              ? const Icon(Icons.smart_toy_rounded,
                  color: Colors.white, size: 15)
              : Text(initial, style: _t(13, FontWeight.w800, Colors.white)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(line.player.name,
                  style: _t(13.5, FontWeight.w800, p.ink), maxLines: 1),
              Text(line.detail,
                  style: _t(11, line.active ? FontWeight.w700 : FontWeight.w500,
                      line.active ? c : p.inkSoft),
                  maxLines: 1),
            ],
          ),
        ),
        if (line.home case final home?)
          Row(children: [
            for (var i = 0; i < 4; i++)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(left: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < home ? c : null,
                  border: Border.all(color: c, width: 1.4),
                ),
              ),
          ])
        else
          SizedBox(
            width: 44,
            child: _Progress(c, line.progress ?? 0, fromLeft: true),
          ),
      ]),
    );
  }
}

Widget _compact(_Parts g) => _BoardLeft(g, (context, h) {
      const gap = 5.0;
      final rowH = ((h - 3 * gap) / 4).clamp(30.0, 46.0);
      final p = context.palette;
      return Row(children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, l) in g.lines.indexed) ...[
                if (i > 0) const SizedBox(height: gap),
                _CompactRow(l, rowH),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 118,
          decoration: BoxDecoration(
            color: g.activeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: g.activeColor, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _die(g, 64),
              const SizedBox(height: 10),
              Text(g.activeName, style: _t(14, FontWeight.w800, p.ink)),
              Text('Your roll',
                  style: _t(12, FontWeight.w700, g.activeColor)),
            ],
          ),
        ),
      ]);
    });

/// A mock option: the real screen's backdrop and skin, our layout on top.
class _MockScreen extends StatelessWidget {
  final Widget child;
  const _MockScreen(this.child);

  @override
  Widget build(BuildContext context) => SkinChrome(
        child: GameBackdrop(
          deep: true,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: child),
          ),
        ),
      );
}

Widget _screen(_Opt o, _Parts Function() make) {
  final g = make();
  return switch (o) {
    _Opt.now => g.real(),
    _Opt.flank => _MockScreen(_Flank(g)),
    _Opt.grid => _MockScreen(_grid(g)),
    _Opt.compact => _MockScreen(_compact(g)),
  };
}

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

/// One phone on a sheet: its heading, a line under it, and the screen.
typedef _Panel = (String title, String sub, Widget Function() screen);

List<_Panel> _options(_Parts Function() game) => [
      for (final o in _Opt.values) (_title[o]!, _sub[o]!, () => _screen(o, game)),
    ];

/// After the pick of A (2026-12-18, "the name cards are too big"): A as
/// first drawn, then smaller cards against the board.
List<_Panel> _sizes(_Parts Function() game) => [
      (
        'A as first drawn · rich cards, 96 tall, full column',
        'for comparison',
        () => _MockScreen(_Flank(game())),
      ),
      (
        'A1 · compact cards, 68 tall, 220 wide',
        "the real card's smallest size; no token slots, home dots only",
        () => _MockScreen(_Flank(game(), cardH: 68, cardW: 220)),
      ),
      (
        'A2 · A1 at 85% · 58 tall, 187 wide',
        'a new smaller card size; same contents, smaller type',
        () => _MockScreen(_Flank(game(), cardH: 68, cardW: 220, scale: 0.85)),
      ),
      (
        'A3 · A1 at 72% · 49 tall, 158 wide',
        'smallest; name, die and dots still readable?',
        () => _MockScreen(_Flank(game(), cardH: 68, cardW: 220, scale: 0.72)),
      ),
    ];

class _Sheet extends StatelessWidget {
  final String heading;
  final Brightness brightness;
  final List<_Panel> panels;
  const _Sheet(this.heading, this.brightness, this.panels);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    Widget phone(_Panel panel) => SizedBox(
          width: _phone.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(panel.$1, style: _t(16, FontWeight.w800, ink)),
              const SizedBox(height: 2),
              Text(panel.$2, style: _t(12, FontWeight.w500, ink)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox.fromSize(
                  size: _phone,
                  child: MediaQuery(
                    data: const MediaQueryData(
                        size: _phone, padding: _pad, viewPadding: _pad),
                    child: Theme(
                      data: AppTheme.build(brightness),
                      child: Builder(builder: (_) => panel.$3()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
    return Material(
      color: const Color(0xFFEDE8DF),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: _t(20, FontWeight.w900, ink)),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              phone(panels[0]),
              const SizedBox(width: 24),
              phone(panels[1]),
            ]),
            const SizedBox(height: 22),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              phone(panels[2]),
              const SizedBox(width: 24),
              phone(panels[3]),
            ]),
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
  Future<ByteData> read(String name) async =>
      ByteData.view((await File('${dir.path}/$name').readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI']) {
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

String get _out => '${Directory.current.path}/screenshots/mockups/f6';

Future<void> _still(WidgetTester tester, String heading, String name,
    Brightness b, List<_Panel> panels) async {
  debugDisableShadows = false;
  try {
    final surface =
        Size(2 * _phone.width + 24 + 40, 2 * (_phone.height + 50) + 22 + 80);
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
          home: _Sheet(heading, b, panels),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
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
    // Dispose the games so their timers are cancelled.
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
    testWidgets('ludo ${b.name}', (t) => _still(t,
        'F6 · Landscape, Ludo (${b.name})', 'ludo_${b.name}', b,
        _options(_ludo)));
    testWidgets('snakes ${b.name}', (t) => _still(t,
        'F6 · Landscape, Snakes & Ladders (${b.name})', 'snakes_${b.name}',
        b, _options(_snakes)));
    testWidgets('A sizes ludo ${b.name}', (t) => _still(t,
        'F6 · A with smaller cards, Ludo (${b.name})',
        'a_sizes_ludo_${b.name}', b, _sizes(_ludo)));
    testWidgets('A sizes snakes ${b.name}', (t) => _still(t,
        'F6 · A with smaller cards, Snakes & Ladders (${b.name})',
        'a_sizes_snakes_${b.name}', b, _sizes(_snakes)));
  }
}
