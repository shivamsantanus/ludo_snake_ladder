// F15 review renders: theme loose ends.
//
//   flutter test tool/screenshots/mockup_f15_test.dart
//   sh tool/screenshots/make_f15_demos.sh
//
// 1. Candy's highlight: six REAL Ludo screens on the Candy theme (Gem tokens,
//    Striped die), red has rolled a 6, each with one "ready to move"
//    highlight. Animated → screenshots/mockups/f15/anim/candy/, joined into
//    MP4 + GIF by make_f15_demos.sh. Sweep (no theme uses it yet) is one of
//    the six, so picking it for Candy also settles loose end (3).
// 2. Neon chrome: real Ludo and Snakes & Ladders screens on Neon with the
//    app palette as it is now (brown) and three navy CANDIDATES, plus Classic
//    Night for reference (it keeps the brown palette whatever is picked).
//    Stills → screenshots/mockups/f15/neon_chrome_{ludo,snakes}.png.
//    PICKED (2026-12-11): C · Violet, now AppPalette.neon in lib/. Since then
//    SkinChrome applies it over any outer palette, so every Neon column
//    renders violet; the A/B palettes below are kept only as a record.
//    Candy's pick was the Dashed ring; Sweep is kept for a future theme.
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// ---------------------------------------------------------------------------
// Fixtures (same mid-game boards as mockup_tokens_test.dart)
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

LudoGame _ludoMidGame({Dice? dice}) {
  final game = LudoGame(_players4, dice: dice);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57;
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54;
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.currentPlayerIndex = 0;
  game.lastRoll = 0;
  return game;
}

int _seedForFirstRoll(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}

SnakeLadderGame _snlMidGame() {
  final game = SnakeLadderGame(_players4, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 37;
  game.lastRoll = 5;
  return game;
}

const _highlightName = {
  TokenHighlight.lift: 'Lift',
  TokenHighlight.dashed: 'Dashed ring',
  TokenHighlight.glow: 'Glow',
  TokenHighlight.sweep: 'Sweep',
  TokenHighlight.ping: 'Ping',
  TokenHighlight.pointer: 'Pointer',
};

String _usedBy(TokenHighlight h) {
  final names = [
    for (final b in CosmeticCatalog.boards)
      if (b.highlight == h) b.name
  ];
  return names.isEmpty ? 'unused' : names.join(', ');
}

// ---------------------------------------------------------------------------
// Neon chrome candidates (mockup only)
// ---------------------------------------------------------------------------

const _neonNavy = AppPalette(
  paper: Color(0xFF141A2E),
  paperDeep: Color(0xFF0A0D1C),
  ink: Color(0xFFE6ECFF),
  inkSoft: Color(0xFF8F9BC4),
  surface: Color(0xFF1A2140),
  surfaceLine: Color(0xFF2B3866),
);

const _neonCyan = AppPalette(
  paper: Color(0xFF121830),
  paperDeep: Color(0xFF0A0D1C),
  ink: Color(0xFFEAF6FF),
  inkSoft: Color(0xFF7FC3D8),
  surface: Color(0xFF151C36),
  surfaceLine: Color(0xFF2F8AA6),
);

const _neonViolet = AppPalette(
  paper: Color(0xFF16142E),
  paperDeep: Color(0xFF0B0A1C),
  ink: Color(0xFFEDE8FF),
  inkSoft: Color(0xFFA79BD0),
  surface: Color(0xFF1F1A3E),
  surfaceLine: Color(0xFF473A7E),
);

/// What `AppTheme.build` would give with [palette] in place of the stock
/// dark one: the palette extension plus the bits of ThemeData derived from it.
ThemeData _withPalette(ThemeData base, AppPalette p) {
  TextStyle? ink(TextStyle? s, Color c) => s?.copyWith(color: c);
  return base.copyWith(
    scaffoldBackgroundColor: p.paper,
    colorScheme: base.colorScheme.copyWith(surface: p.paper),
    textTheme: base.textTheme.copyWith(
      headlineLarge: ink(base.textTheme.headlineLarge, p.ink),
      titleLarge: ink(base.textTheme.titleLarge, p.ink),
      titleMedium: ink(base.textTheme.titleMedium, p.ink),
      bodyMedium: ink(base.textTheme.bodyMedium, p.inkSoft),
    ),
    appBarTheme: base.appBarTheme.copyWith(
      foregroundColor: p.ink,
      titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(color: p.ink),
    ),
    cardTheme: base.cardTheme.copyWith(color: p.surface),
    extensions: [
      p,
      base.extension<BoardSkin>()!,
      base.extension<TokenSkin>()!,
      base.extension<DiceSkin>()!,
    ],
  );
}

ThemeData _themeFor(String id, Brightness b, {AppPalette? palette}) {
  final item = CosmeticCatalog.board(id);
  final base = AppTheme.build(b,
      skin: item.skinFor(b), tokens: item.tokenSkin, dice: item.diceSkin);
  return palette == null ? base : _withPalette(base, palette);
}

// ---------------------------------------------------------------------------
// Review widgets
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const Size _phone = Size(360, 800);
const double _fps = 25;

/// A real game screen at phone size, scaled to fit, under [theme].
class _Phone extends StatelessWidget {
  final String title;
  final String subtitle;
  final ThemeData theme;
  final Widget screen;
  final double scale;

  /// Show only this part of the phone (phone coordinates), zoomed by
  /// [scale]. Null = the whole phone.
  final Rect? window;
  const _Phone(this.title, this.subtitle, this.theme, this.screen,
      {this.scale = 1, this.window});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final phone = SizedBox.fromSize(
      size: _phone,
      child: MediaQuery(
        data: mq.copyWith(size: _phone),
        child: Theme(data: theme, child: screen),
      ),
    );
    final w = window;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(title,
          style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF222222))),
      Text(subtitle,
          style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 12,
              color: Color(0xFF666666))),
      const SizedBox(height: 6),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF999999)),
        ),
        width: (w?.width ?? _phone.width) * scale,
        height: (w?.height ?? _phone.height) * scale,
        child: w == null
            ? FittedBox(child: phone)
            : ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  maxWidth: double.infinity,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Transform.translate(
                    offset: -w.topLeft * scale,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.topLeft,
                      child: phone,
                    ),
                  ),
                ),
              ),
      ),
    ]);
  }
}

class _Sheet extends StatelessWidget {
  final List<Widget> phones;
  final int columns;
  const _Sheet(this.phones, {required this.columns});
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < phones.length; i += columns) {
      rows.add(Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in phones.skip(i).take(columns))
            Padding(padding: const EdgeInsets.all(10), child: p),
        ],
      ));
    }
    return Material(
      color: Colors.white,
      child: Align(
        alignment: Alignment.topLeft,
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surface, fonts, capture
// ---------------------------------------------------------------------------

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
  const pad = FakeViewPadding(top: 24 * _dpr, bottom: 16 * _dpr);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey key, Widget home) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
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

/// Rolls the 6 on every Ludo screen in the tree so red's tokens highlight.
Future<void> _rollAll(WidgetTester tester) async {
  final dice = find.byKey(const ValueKey('dice-tap'));
  final n = dice.evaluate().length;
  // Call the handler rather than tap: a zoomed crop can clip the die away.
  for (var i = 0; i < n; i++) {
    tester.widget<GestureDetector>(dice.at(i)).onTap!();
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1000));
  await tester.pump(const Duration(milliseconds: 500));
}

String get _out => '${Directory.current.path}/screenshots/mockups/f15';

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // 1. Candy × every highlight, animated, on the real Ludo screen: whole
  //    phones, and red's corner zoomed 2x (same screens, cropped).
  for (final (name, scale, window) in [
    ('candy', 0.62, null),
    ('candy_zoom', 2.0, const Rect.fromLTWH(14, 296, 232, 196)),
  ]) {
    testWidgets('$name highlight frames', (tester) async {
      debugDisableShadows = false;
      try {
        final tile = (window?.size ?? _phone) * scale;
        _surface(tester, Size(3 * (tile.width + 20), 2 * (tile.height + 76)));
        final key = GlobalKey();
        final candy = _themeFor('candy', Brightness.light);
        await tester.pumpWidget(_app(
          key,
          _Sheet(columns: 3, [
            for (final h in TokenHighlight.values)
              _Phone(
                _highlightName[h]!,
                h == TokenHighlight.pointer
                    ? 'Candy now'
                    : 'now: ${_usedBy(h)}',
                candy.copyWith(extensions: [
                  ...candy.extensions.values.where((e) => e is! TokenSkin),
                  CosmeticCatalog.board('candy')
                      .tokenSkin
                      .copyWith(highlight: h),
                ]),
                LudoScreen(
                  players: _players4,
                  existingGame:
                      _ludoMidGame(dice: Dice(seed: _seedForFirstRoll(6))),
                ),
                scale: scale,
                window: window,
              ),
          ]),
        ));
        await tester.pump();
        await _rollAll(tester);

        final dir = Directory('$_out/anim/$name')..createSync(recursive: true);
        for (final f in dir.listSync().whereType<File>()) {
          if (f.path.endsWith('.png')) f.deleteSync();
        }
        // 3.2 s is whole loops of every highlight (Dashed: one turn).
        final frames = (3.2 * _fps).round();
        for (var i = 0; i < frames; i++) {
          await tester.runAsync(() => _snap(
              key, '${dir.path}/f_${i.toString().padLeft(3, '0')}.png',
              ratio: window == null ? 2 : 1.25));
          await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
        }
        print('$name: $frames frames → ${dir.path}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 12));
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  // 2. Neon chrome candidates, stills.
  for (final game in ['ludo', 'snakes']) {
    testWidgets('neon chrome $game', (tester) async {
      debugDisableShadows = false;
      try {
        _surface(tester, const Size(5 * 380, 800 + 76));
        final key = GlobalKey();
        Widget screen() => game == 'ludo'
            ? LudoScreen(
                players: _players4,
                existingGame:
                    _ludoMidGame(dice: Dice(seed: _seedForFirstRoll(6))))
            : SnakeLadderScreen(
                players: _players4, existingGame: _snlMidGame());
        await tester.pumpWidget(_app(
          key,
          _Sheet(columns: 5, [
            _Phone('Neon now', 'the real app (lib/)',
                _themeFor('neon', Brightness.light), screen()),
            _Phone('A · Navy', 'chrome in the board\'s navy',
                _themeFor('neon', Brightness.dark, palette: _neonNavy),
                screen()),
            _Phone('B · Cyan edge', 'navy, cyan outlines',
                _themeFor('neon', Brightness.dark, palette: _neonCyan),
                screen()),
            _Phone('C · Violet', 'indigo panels',
                _themeFor('neon', Brightness.dark, palette: _neonViolet),
                screen()),
            _Phone('Classic Night', 'reference: stays as is',
                _themeFor('classic', Brightness.dark), screen()),
          ]),
        ));
        await tester.pump();
        if (game == 'ludo') {
          await _rollAll(tester);
        } else {
          await tester.pump(const Duration(milliseconds: 700));
        }
        await tester.runAsync(
            () => _snap(key, '$_out/neon_chrome_$game.png', ratio: 1.5));
        print('neon chrome $game → $_out/neon_chrome_$game.png');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 12));
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
