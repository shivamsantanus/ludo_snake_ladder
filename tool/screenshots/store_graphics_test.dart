// ignore_for_file: invalid_use_of_visible_for_testing_member
// Google Play store graphics, drawn from the REAL screens and boards at full
// size: 6 phone screenshots (1080x1920) and the feature graphic (1024x500).
//
//   flutter test tool/screenshots/store_graphics_test.dart
//   python tool/screenshots/flatten_store_graphics.py   (Play wants no alpha)
//
// Output: store/graphics/*.png. Game screens are cropped below the ad slot
// (it is an empty placeholder in tests). No coin is shown.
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
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/player_setup_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _players = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

final _key = GlobalKey();

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String n) => File('$dir/$n')
      .readAsBytes()
      .then((b) => ByteData.view(b.buffer));
  for (final family in ['Roboto', 'Segoe UI', 'sans-serif']) {
    final f = FontLoader(family);
    for (final w in ['regular', 'medium', 'bold', 'black']) {
      f.addFont(read('roboto-$w.ttf'));
    }
    await f.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('materialicons-regular.otf')))
      .load();
}

LudoGame _ludo() {
  final g = LudoGame(_players);
  final t = g.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57;
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54;
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  g.currentPlayerIndex = 0;
  g.lastRoll = 6;
  return g;
}

final _layout = BoardLayout.classic();

/// Squares near the wanted ones where a token can really rest.
Map<String, int> _places() {
  int rest(int n) {
    while (_layout.snakes.containsKey(n) || _layout.ladders.containsKey(n)) {
      n++;
    }
    return n;
  }

  return {'p0': rest(45), 'p1': rest(68), 'p2': rest(23), 'p3': rest(85)};
}

SnakeLadderGame _snl() {
  final g = SnakeLadderGame(_players, layout: _layout);
  g.positions.addAll(_places());
  g.lastRoll = 5;
  return g;
}

ThemeData _theme(BoardThemeItem b, {Brightness mode = Brightness.light}) {
  final skin = b.skinFor(mode);
  return AppTheme.build(skin.chrome ?? mode,
      skin: skin, tokens: b.tokenSkin, dice: b.diceSkin, look: b.look);
}

/// The real app showing [home] on a 360 x [height] dp phone.
Widget _phone(Widget home, {String board = 'classic', double height = 800}) {
  final item = CosmeticCatalog.board(board);
  return MediaQuery(
    data: MediaQueryData(
      size: Size(360, height),
      devicePixelRatio: 2.6,
      padding: const EdgeInsets.only(top: 24, bottom: 16),
      viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
    ),
    child: SettingsScope(
      settings: SettingsController(boardThemeId: board),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(item),
        home: home,
      ),
    ),
  );
}

/// Rows [top]..[bottom] (dp) of the phone, filling the width given.
Widget _crop(Widget phone, double top, double bottom, {double height = 800}) =>
    AspectRatio(
      aspectRatio: 360 / (bottom - top),
      child: FittedBox(
        child: SizedBox(
          width: 360,
          height: bottom - top,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: height,
              maxHeight: height,
              child: Transform.translate(
                offset: Offset(0, -top),
                child: SizedBox(width: 360, height: height, child: phone),
              ),
            ),
          ),
        ),
      ),
    );

Widget _canvas(Size size, Color color, Widget child) => RepaintBoundary(
      key: _key,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: color,
          child: SizedBox.fromSize(size: size, child: child),
        ),
      ),
    );

/// Caption above, app panel below.
Widget _poster(Color color, String caption, Widget panel,
        {Color ink = Colors.white, bool framed = true}) =>
    _canvas(
      const Size(1080, 1920),
      color,
      Column(children: [
        SizedBox(
          height: 356,
          child: Center(
            child: Text(
              caption,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 88,
                height: 1.08,
                letterSpacing: -1,
                fontWeight: FontWeight.w900,
                color: ink,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 952,
          child: framed
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(52),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 50,
                          offset: Offset(0, 22)),
                    ],
                  ),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(52), child: panel),
                )
              : panel,
        ),
      ]),
    );

void graphic(String name, Size size, Widget Function() build,
    {Future<void> Function(WidgetTester)? act}) {
  testWidgets(name, (tester) async {
    debugDisableShadows = false;
    try {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(Align(
          alignment: Alignment.topLeft,
          child: build()));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      if (act != null) await act(tester);
      await tester.runAsync(() async {
        final box =
            _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage();
        expect(image.width, size.width);
        expect(image.height, size.height);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('store/graphics/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      debugDisableShadows = true;
    }
  });
}

Widget _board(String id, {required bool ludo}) {
  final item = CosmeticCatalog.board(id);
  return SizedBox.square(
    dimension: 336,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(item),
      home: Material(
        type: MaterialType.transparency,
        child: ludo
            ? LudoBoard(game: _ludo(), onTokenTap: (_) {})
            : SnakeLadderBoardView(
                positions: _places(),
                players: _players,
                snakes: _layout.snakes,
                ladders: _layout.ladders,
              ),
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const poster = Size(1080, 1920);
  const top = 194.0, bottom = 762.0; // player cards to the dice dock

  graphic(
    '01_ludo',
    poster,
    () => _poster(
      const Color(0xFFB93232),
      'Race all four\ntokens home',
      _crop(
          _phone(LudoScreen(
              players: _players,
              existingGame: _ludo())),
          top,
          bottom),
    ),
  );

  graphic(
    '02_snakes_and_ladders',
    poster,
    () => _poster(
      const Color(0xFF2B7D3A),
      'Climb the ladders,\ndodge the snakes',
      _crop(
          _phone(SnakeLadderScreen(players: _players, existingGame: _snl())),
          top,
          bottom),
    ),
  );

  graphic(
    '03_players_and_bots',
    poster,
    () => _poster(
      const Color(0xFF2C659A),
      'Pass the phone\nor play the bots',
      _crop(
          _phone(const PlayerSetupScreen(gameType: GameType.ludo), height: 840),
          146,
          714,
          height: 840),
    ),
    act: (t) async {
      await t.tap(find.text('3'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      for (final i in [1, 2]) {
        await t.tap(find.byIcon(Icons.smart_toy_rounded).at(i));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }
    },
  );

  graphic(
    '04_themes',
    poster,
    () => _poster(
      const Color(0xFFF2B632),
      'Change the look\nof the whole game',
      ink: const Color(0xFF3A2A00),
      framed: false,
      SizedBox(
        height: 1500,
        child: Column(children: [
          for (final row in const [
            [('wood', true), ('ocean', false)],
            [('candy', false), ('neon', true)],
            [('ocean', true), ('wood', false)],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final (id, ludo) in row)
                    SizedBox.square(
                      dimension: 464,
                      child: FittedBox(child: _board(id, ludo: ludo)),
                    ),
                ],
              ),
            ),
        ]),
      ),
    ),
  );

  graphic(
    '05_neon_ludo',
    poster,
    () => _poster(
      const Color(0xFF2A1C5C),
      'Light up the\nboard in Neon',
      _crop(
          _phone(
              LudoScreen(
                  players: _players,
                  existingGame: _ludo()),
              board: 'neon'),
          top,
          bottom),
    ),
  );

  graphic(
    '06_ocean_snakes',
    poster,
    () => _poster(
      const Color(0xFF0E6B7C),
      'Race to 100\nunder the sea',
      _crop(
          _phone(SnakeLadderScreen(players: _players, existingGame: _snl()),
              board: 'ocean'),
          top,
          bottom),
    ),
  );

  Widget tilted(Widget board, double side, double degrees) => Transform.rotate(
        angle: degrees * math.pi / 180,
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [
            BoxShadow(
                color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14))
          ]),
          child: SizedBox.square(
              dimension: side, child: FittedBox(child: board)),
        ),
      );

  graphic(
    'feature_graphic',
    const Size(1024, 500),
    () => _canvas(
      const Size(1024, 500),
      const Color(0xFF6B3F1A),
      ClipRect(
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(
              left: -130,
              top: 40,
              child: tilted(_board('classic', ludo: true), 420, -14)),
          Positioned(
              right: -130,
              top: 40,
              child: tilted(_board('classic', ludo: false), 420, 14)),
          const Center(
            child: Text(
              'Ludo\n& Snakes\nand Ladders',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 64,
                height: 1.08,
                letterSpacing: -1,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ]),
      ),
    ),
  );
}
