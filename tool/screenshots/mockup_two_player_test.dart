// Review renders: what to do with the empty space on a 2-player Ludo screen.
//
//   flutter test tool/screenshots/mockup_two_player_test.dart
//
// Mockup only: the real header, ad slot, backdrop, player cards and board,
// laid out here so each option can be compared without touching lib/. The
// layout maths mirrors LudoScreen._buildPlay (gap, card growth, board size).
//
// Surface: the user's Redmi (1080x2340 @ 440 dpi = 393x851 dp, gesture nav).
//
// Today     red + green on top, the bottom card row empty.
// A         seats diagonal (red top-left, yellow bottom-right); each card in
//           its own corner, pinned under the ad as today.
// B         seats diagonal, each card the full row.
// C         A, with the leftover height split above and below.
// D         seats unchanged (red + green), no bottom row, block centred.
//
// Picked: C (user, 2026-12-13). Built in F18 (PROJECT_PLAN.md).
//
// → screenshots/mockups/two_player/{red_turn,yellow_turn,dark}.png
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
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_header.dart';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const _players2 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
];

/// A mid-game 2-player match. [diagonal] seats Ben on yellow (opposite
/// corner) instead of green.
LudoGame _game({required bool diagonal, required int current}) {
  final g = LudoGame(_players2);
  final second = diagonal ? LudoColor.yellow : LudoColor.green;
  g.playerColors['p1'] = second;
  g.tokens['p1'] = [
    for (var i = 0; i < 4; i++) LudoToken(color: second, id: i),
  ];
  const red = [0, 14, 31, 57];
  const other = [0, 0, 9, 24];
  for (var i = 0; i < 4; i++) {
    g.tokens['p0']![i].steps = red[i];
    g.tokens['p1']![i].steps = other[i];
  }
  g.captures['p0'] = 1;
  g.currentPlayerIndex = current;
  g.lastRoll = current == 0 ? 4 : 6;
  return g;
}

enum _Opt { today, corners, fullWidth, cornersCentred, keepSeatsCentred }

const _title = {
  _Opt.today: 'Today',
  _Opt.corners: 'A · Diagonal, corner cards',
  _Opt.fullWidth: 'B · Diagonal, full-width cards',
  _Opt.cornersCentred: 'C · A, centred',
  _Opt.keepSeatsCentred: 'D · Keep red + green, centred',
};

const _sub = {
  _Opt.today: 'red + green on top; the bottom row stays empty',
  _Opt.corners: 'Ben moves to yellow (opposite corner, as in real Ludo); '
      'each card by its own yard',
  _Opt.fullWidth: 'same seats; a lone card takes the whole row',
  _Opt.cornersCentred: 'the leftover height is split above and below',
  _Opt.keepSeatsCentred: 'no seat change; drop the bottom row and centre '
      'cards + board',
};

bool _diagonal(_Opt o) =>
    o == _Opt.corners || o == _Opt.fullWidth || o == _Opt.cornersCentred;

// ---------------------------------------------------------------------------
// The mock Ludo screen (mirrors LudoScreen's build + _buildPlay)
// ---------------------------------------------------------------------------

class _MockLudo extends StatelessWidget {
  final _Opt opt;
  final int current;
  const _MockLudo(this.opt, {this.current = 0});

  @override
  Widget build(BuildContext context) => SkinChrome(
        child: GameBackdrop(
          deep: true,
          child: Builder(
            builder: (context) => Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(children: [
                  GameHeader(title: 'Ludo', onHelp: () {}),
                  Expanded(child: _body(context)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _body(BuildContext context) {
    final game = _game(diagonal: _diagonal(opt), current: current);
    const corner = {
      LudoColor.red: Alignment.topLeft,
      LudoColor.green: Alignment.topRight,
      LudoColor.blue: Alignment.bottomLeft,
      LudoColor.yellow: Alignment.bottomRight,
    };

    Widget card(LudoColor? color, double height, Widget die) {
      if (color == null) return SizedBox(height: height);
      final player = _players2.firstWhere((p) => game.playerColors[p.id] == color);
      final active = color == game.currentColor;
      return LudoPlayerCard(
        name: player.name,
        isBot: false,
        color: color.color,
        active: active,
        dieOnRight: corner[color]!.x < 0,
        tokensHome: game.tokensHome(player.id),
        tokensInPlay: game.tokensInPlay(player.id),
        captures: game.captures[player.id] ?? 0,
        height: height,
        status: active ? 'Your roll' : null,
        die: active ? die : null,
      );
    }

    // Rows of seats, top then bottom; null = empty seat.
    final (List<LudoColor?> topRow, List<LudoColor?>? bottomRow) =
        switch (opt) {
      _Opt.today => (
          [LudoColor.red, LudoColor.green],
          [null, null], // blue + yellow seats are empty
        ),
      _Opt.corners || _Opt.cornersCentred => (
          [LudoColor.red, null],
          [null, LudoColor.yellow],
        ),
      _Opt.fullWidth => ([LudoColor.red], [LudoColor.yellow]),
      _Opt.keepSeatsCentred => ([LudoColor.red, LudoColor.green], null),
    };
    final centred =
        opt == _Opt.cornersCentred || opt == _Opt.keepSeatsCentred;
    final rowCount = bottomRow == null ? 1 : 2;

    return Column(children: [
      const BannerAdSlot(),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          const gap = 10.0;
          const top = 6.0;
          const bottom = 6.0;
          final width = math.max(0.0, box.maxWidth - 24);
          final slack = math.max(
              0.0,
              box.maxHeight -
                  (width +
                      rowCount * LudoPlayerCard.minHeight +
                      rowCount * gap +
                      top +
                      bottom));
          final cardH = (LudoPlayerCard.minHeight + slack / rowCount)
              .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
              .toDouble();
          final side = math.max(
              0.0,
              math.min(width,
                  box.maxHeight - rowCount * (cardH + gap) - top - bottom));
          final rows = math.min(width, math.max(side, 340.0));
          final die = DiceWidget(
            value: game.lastRoll,
            accent: game.currentColor.color,
            onRoll: () {},
            size: LudoPlayerCard.dieSizeFor(cardH),
            rollStyle: DiceRollStyle.toss,
            showTimerRing: false,
            showHint: false,
          );

          Widget row(List<LudoColor?> seats) {
            if (seats.length == 1) return card(seats.single, cardH, die);
            final left = seats[0], right = seats[1];
            // A lone card in its corner keeps the active share (3:2).
            int flex(LudoColor? c) => c == null
                ? 2
                : (c == game.currentColor || left == null || right == null)
                    ? 3
                    : 2;
            final lf = flex(left), rf = flex(right);
            return LayoutBuilder(builder: (context, b) {
              final share = (b.maxWidth - 10) * lf / (lf + rf);
              return Row(children: [
                SizedBox(width: share, child: card(left, cardH, die)),
                const SizedBox(width: 10),
                Expanded(child: card(right, cardH, die)),
              ]);
            });
          }

          return Align(
            alignment: centred ? Alignment.center : Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: top, bottom: centred ? bottom : 0),
              child: SizedBox(
                width: rows,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  row(topRow),
                  const SizedBox(height: gap),
                  SizedBox.square(
                    dimension: math.min(side, rows),
                    child: LudoBoard(
                      game: game,
                      onTokenTap: (_) {},
                      activeColor: game.currentColor,
                    ),
                  ),
                  if (bottomRow != null) ...[
                    const SizedBox(height: gap),
                    row(bottomRow),
                  ],
                ]),
              ),
            ),
          );
        }),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Sheet helpers (as in the other mockup tests)
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const _ink = Color(0xFF222222);
const _soft = Color(0xFF666666);

/// The Redmi's screen in dp, and its system insets.
const _phone = Size(393, 851);
const _insets = EdgeInsets.only(top: 30, bottom: 16);

class _Panel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _Panel(this.title, this.subtitle, this.child);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _phone.width + 10,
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
      ]),
    );
  }
}

class _Sheet extends StatelessWidget {
  final String heading;
  final List<Widget> panels;
  const _Sheet(this.heading, this.panels);
  @override
  Widget build(BuildContext context) {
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

ThemeData _theme(Brightness b) {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(b,
      skin: item.skinFor(b),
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

String get _out => '${Directory.current.path}/screenshots/mockups/two_player';

Future<void> _still(WidgetTester tester, List<Widget> panels, String heading,
    String name, {Brightness b = Brightness.light}) async {
  debugDisableShadows = false;
  try {
    final surface =
        Size(panels.length * (_phone.width + 30) + 30, _phone.height + 140);
    tester.view.physicalSize = surface * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(SettingsScope(
      settings: SettingsController(
          themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(b),
          home: _Sheet(heading, panels),
        ),
      ),
    ));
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

  testWidgets("red's turn", (tester) async {
    await _still(
      tester,
      [
        for (final o in _Opt.values)
          _Panel(_title[o]!, _sub[o]!, _MockLudo(o)),
      ],
      "2-player Ludo · Asha's turn (Redmi 393×851)",
      'red_turn',
    );
  });

  testWidgets("other player's turn", (tester) async {
    await _still(
      tester,
      [
        for (final o in _Opt.values)
          _Panel(_title[o]!, _sub[o]!, _MockLudo(o, current: 1)),
      ],
      "2-player Ludo · Ben's turn: the die moves to Ben's card",
      'yellow_turn',
    );
  });

  testWidgets('dark', (tester) async {
    await _still(
      tester,
      [
        for (final o in _Opt.values)
          _Panel(_title[o]!, _sub[o]!, _MockLudo(o)),
      ],
      '2-player Ludo · Classic Night',
      'dark',
      b: Brightness.dark,
    );
  });
}
