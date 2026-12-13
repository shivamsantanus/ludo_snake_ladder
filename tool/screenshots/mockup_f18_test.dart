// Review renders for F18's two open questions (PROJECT_PLAN.md).
//
//   flutter test tool/screenshots/mockup_f18_test.dart
//
// Mockup only: nothing in lib/ changes. The board is the real LudoBoard inside
// a RotatedBox, so the stars and token faces lie on their side here; the real
// build turns the layout, not the picture, and keeps them upright.
//
// Q1  Where an online player picks their colour.
//       A  a swatch row on your own seat in the room
//       B  "My colour" in Settings, used in every online room
//       C  both: Settings gives the default, the room row changes it
// Q2  A shared phone (local game, 2+ humans): does the board turn?
//       1  no: player 1 stays bottom-left the whole game
//       2  yes: it turns so the human whose turn it is sits bottom-left
//
// Picked (user, 2026-12-13): Q1 = A, Q2 = 1. The third sheet is the REAL
// LudoScreen as built, for a look at the result.
//
// → screenshots/mockups/f18/{q1_colour_pick,q2_shared_phone,built}.png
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
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_dock.dart';
import 'package:ludo_snake_ladder/widgets/game_header.dart';

// ---------------------------------------------------------------------------
// Q2: the shared phone
// ---------------------------------------------------------------------------

const _players2 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerAmber),
];

LudoGame _game(int current) {
  final g = LudoGame(_players2);
  g.playerColors['p1'] = LudoColor.yellow;
  g.tokens['p1'] = [
    for (var i = 0; i < 4; i++) LudoToken(color: LudoColor.yellow, id: i),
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

/// Layout C with the board turned so [bottomLeft] has the bottom-left yard.
class _MockLudo extends StatelessWidget {
  final int current;

  /// Index of the player whose yard is bottom-left.
  final int bottomLeft;
  const _MockLudo({required this.current, required this.bottomLeft});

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
    final game = _game(current);
    final me = _players2[bottomLeft];
    final other = _players2[1 - bottomLeft];

    Widget card(Player? player, double height, Widget die, bool left) {
      if (player == null) return SizedBox(height: height);
      final color = game.playerColors[player.id]!;
      final active = color == game.currentColor;
      return LudoPlayerCard(
        name: player.name,
        isBot: false,
        color: color.color,
        active: active,
        dieOnRight: left,
        tokensHome: game.tokensHome(player.id),
        tokensInPlay: game.tokensInPlay(player.id),
        captures: game.captures[player.id] ?? 0,
        height: height,
        status: active ? 'Your roll' : null,
        die: active ? die : null,
      );
    }

    return Column(children: [
      const BannerAdSlot(),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          const gap = 10.0;
          const pad = 6.0;
          final width = math.max(0.0, box.maxWidth - 24);
          final slack = math.max(
              0.0,
              box.maxHeight -
                  (width + 2 * LudoPlayerCard.minHeight + 2 * gap + 2 * pad));
          final cardH = (LudoPlayerCard.minHeight + slack / 2)
              .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
              .toDouble();
          final side = math.max(0.0,
              math.min(width, box.maxHeight - 2 * (cardH + gap) - 2 * pad));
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

          // A lone card in its corner keeps the active share (3:2).
          Widget row(Player? left, Player? right) =>
              LayoutBuilder(builder: (context, b) {
                final share = (b.maxWidth - 10) * (left == null ? 2 : 3) / 5;
                return Row(children: [
                  SizedBox(width: share, child: card(left, cardH, die, true)),
                  const SizedBox(width: 10),
                  Expanded(child: card(right, cardH, die, false)),
                ]);
              });

          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: pad),
              child: SizedBox(
                width: rows,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  row(null, other),
                  const SizedBox(height: gap),
                  SizedBox.square(
                    dimension: math.min(side, rows),
                    // Red (Asha) is drawn top-left, yellow (Ben) bottom-right.
                    child: RotatedBox(
                      quarterTurns: bottomLeft == 0 ? 3 : 1,
                      child: LudoBoard(
                        game: game,
                        onTokenTap: (_) {},
                        activeColor: game.currentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: gap),
                  row(me, null),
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
// Q1: the online colour pick
// ---------------------------------------------------------------------------

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag(this.label, this.color);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}

class _Swatches extends StatelessWidget {
  final Color selected;
  final double size;
  const _Swatches(this.selected, {this.size = 26});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in AppColors.players)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c == selected ? context.palette.ink : Colors.white,
                    width: c == selected ? 2 : 1.5,
                  ),
                  boxShadow: c == selected
                      ? [
                          BoxShadow(
                              color: c.withValues(alpha: 0.5),
                              blurRadius: 6,
                              offset: const Offset(0, 2)),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: c == selected
                    ? Icon(Icons.check_rounded,
                        color: Colors.white, size: size * 0.58)
                    : null,
              ),
            ),
        ],
      );
}

/// A room seat as in `lobby_screen.dart`; [picker] adds option A's row.
class _Seat extends StatelessWidget {
  final int index;
  final String name;
  final Color color;
  final bool you;
  final bool picker;
  const _Seat(this.index, this.name, this.color,
      {this.you = false, this.picker = false});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: Text('${index + 1}',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name,
                style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 16)),
          ),
          if (you) const _Tag('You', AppColors.playerBlue),
          if (index == 0) const _Tag('Host', AppColors.primary),
        ]),
        if (picker) ...[
          const SizedBox(height: 10),
          Row(children: [
            Text('Your colour',
                style: AppTextStyles.body
                    .copyWith(fontSize: 13, color: palette.inkSoft)),
            const Spacer(),
            _Swatches(color),
          ]),
        ],
      ]),
    );
  }
}

/// The room screen as a guest (Ben) sees it.
class _MockRoom extends StatelessWidget {
  final bool picker;
  final String? note;
  const _MockRoom({required this.picker, this.note});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Room')),
      body: PaperBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.4)),
                  boxShadow: kSoftShadow,
                ),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(children: [
                  Text('Share this code',
                      style: AppTextStyles.body
                          .copyWith(fontSize: 13, color: palette.inkSoft)),
                  const SizedBox(height: 8),
                  const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('K7QX',
                            style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 8,
                                color: AppColors.primaryDeep)),
                        SizedBox(width: 12),
                        Icon(Icons.copy_rounded, color: AppColors.primaryDeep),
                      ]),
                ]),
              ),
              const SizedBox(height: 24),
              Row(children: [
                Text('Players',
                    style: AppTextStyles.title
                        .copyWith(fontSize: 18, color: palette.ink)),
                const Spacer(),
                Text('3 / 4',
                    style: AppTextStyles.body
                        .copyWith(fontSize: 14, color: palette.inkSoft)),
              ]),
              const SizedBox(height: 12),
              const _Seat(0, 'Asha', AppColors.playerRed),
              _Seat(1, 'Ben', AppColors.playerBlue, you: true, picker: picker),
              const _Seat(2, 'Chitra', AppColors.playerGreen),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                  child: Text(note!,
                      style: AppTextStyles.body
                          .copyWith(fontSize: 12, color: palette.inkSoft)),
                ),
              const SizedBox(height: 26),
              Column(children: [
                const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, value: 0.7)),
                const SizedBox(height: 10),
                Text('Waiting for Asha to start the match',
                    style: AppTextStyles.body
                        .copyWith(fontSize: 14, color: palette.inkSoft)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings with option B's "My colour" section at the top.
class _MockSettings extends StatelessWidget {
  const _MockSettings();

  Widget _section(BuildContext context, String title, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(title,
                style: AppTextStyles.title
                    .copyWith(fontSize: 15, color: context.palette.inkSoft)),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: context.palette.surfaceLine),
              boxShadow: kSoftShadow,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: child,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget seg(String label, bool on) => Expanded(
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : palette.inkSoft)),
          ),
        );
    Widget toggle(IconData icon, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(icon, color: palette.inkSoft, size: 22),
            const SizedBox(width: 12),
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        color: palette.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600))),
            Switch(value: true, onChanged: (_) {}),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PaperBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _section(
                context,
                'My colour',
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Swatches(AppColors.playerBlue, size: 34),
                        const SizedBox(height: 10),
                        Text(
                            'Your pieces in online games. Other players '
                            'keep theirs; if one clashes with yours, your '
                            'phone shows them in a free colour.',
                            style: AppTextStyles.body.copyWith(
                                fontSize: 12, color: palette.inkSoft)),
                      ]),
                ),
              ),
              const SizedBox(height: 24),
              _section(
                context,
                'Appearance',
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    seg('System', false),
                    seg('Light', true),
                    seg('Dark', false),
                  ]),
                ),
              ),
              const SizedBox(height: 24),
              _section(
                context,
                'Sound & haptics',
                Column(children: [
                  toggle(Icons.volume_up_rounded, 'Sound effects'),
                  Divider(height: 1, color: palette.surfaceLine),
                  toggle(Icons.music_note_rounded, 'Music'),
                  Divider(height: 1, color: palette.surfaceLine),
                  toggle(Icons.vibration_rounded, 'Vibration'),
                ]),
              ),
            ],
          ),
        ),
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

String get _out => '${Directory.current.path}/screenshots/mockups/f18';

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

  testWidgets('Q1 colour pick', (tester) async {
    await _still(
      tester,
      const [
        _Panel(
          'A · Pick in the room',
          'a swatch row on your own seat; chosen per room, where you see '
              "the others' colours",
          _MockRoom(picker: true),
        ),
        _Panel(
          'B · "My colour" in Settings',
          'picked once, used in every online room',
          _MockSettings(),
        ),
        _Panel(
          'B · the room (no picker)',
          'your seat just shows the colour from Settings',
          _MockRoom(picker: false),
        ),
        _Panel(
          'C · Both',
          'Settings gives the default (panel 2); the room row changes it '
              'for this match',
          _MockRoom(picker: true, note: 'Starts on your colour from Settings.'),
        ),
      ],
      'F18 Q1 · Online: where do you pick your colour? (Ben\'s phone)',
      'q1_colour_pick',
    );
  });

  testWidgets('Q2 shared phone', (tester) async {
    await _still(
      tester,
      const [
        _Panel("1 · Board stays · Asha's turn",
            'player 1 (Asha) is bottom-left all game', 
            _MockLudo(current: 0, bottomLeft: 0)),
        _Panel("1 · Board stays · Ben's turn",
            'nothing moves but the die: it goes to Ben\'s card, top-right',
            _MockLudo(current: 1, bottomLeft: 0)),
        _Panel("2 · Board turns · Asha's turn",
            'the human whose turn it is sits bottom-left',
            _MockLudo(current: 0, bottomLeft: 0)),
        _Panel("2 · Board turns · Ben's turn",
            'the whole board spins half a turn; every token changes place '
                'on screen',
            _MockLudo(current: 1, bottomLeft: 1)),
      ],
      'F18 Q2 · One shared phone, 2 humans: does the board turn each turn?',
      'q2_shared_phone',
    );
  });

  testWidgets('built', (tester) async {
    LudoGame mid(List<Player> players) {
      final g = LudoGame(players);
      const steps = [
        [0, 14, 31, 57],
        [0, 0, 9, 24],
        [0, 3, 0, 40],
        [0, 0, 0, 17],
      ];
      for (var p = 0; p < players.length; p++) {
        for (var i = 0; i < 4; i++) {
          g.tokens[players[p].id]![i].steps = steps[p][i];
        }
      }
      g.homeOrder[players[0].id]!.add(3);
      return g;
    }

    const two = [
      Player(id: 'p0', name: 'Asha', color: AppColors.playerBlue),
      Player(id: 'p1', name: 'Ben', color: AppColors.playerRed),
    ];
    const three = [
      Player(id: 'p0', name: 'Asha', color: AppColors.playerGreen),
      Player(id: 'p1', name: 'Ben', color: AppColors.playerRed),
      Player(id: 'p2', name: 'Chitra', color: AppColors.playerBlue),
    ];
    const four = [
      Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
      Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
      Player(id: 'p2', name: 'Chitra', color: AppColors.playerAmber),
      Player(id: 'p3', name: 'Dev', color: AppColors.playerBlue),
    ];
    await _still(
      tester,
      [
        _Panel('2 players', 'Asha picked blue, Ben red; Asha bottom-left',
            LudoScreen(players: two, existingGame: mid(two))),
        _Panel('3 players', 'Asha picked green; the fourth yard is empty',
            LudoScreen(players: three, existingGame: mid(three))),
        _Panel('4 players', 'player 1 bottom-left, the rest clockwise',
            LudoScreen(players: four, existingGame: mid(four))),
      ],
      'F18 as built · the real Ludo screen (Redmi 393×851)',
      'built',
    );
  });
}
