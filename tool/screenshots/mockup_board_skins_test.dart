// Theme review sheets (F1, F2): every theme in the cosmetic catalog (board +
// token design; the Ludo shots are mid-turn, so no highlight shows),
// rendered on the REAL Ludo and Snakes & Ladders screens (mid-game), in light
// and dark app mode. Add a theme to `CosmeticCatalog.boards` and re-run to see
// it beside the others. (F1's candidate skins were picked from this tool.)
//
//   flutter test tool/screenshots/mockup_board_skins_test.dart
//   python tool/screenshots/make_skin_sheets.py
//
// Output: screenshots/mockups/board_skins/<id>_{ludo,snakes}.png, then the
// sheets sheet_ludo.png / sheet_snakes.png beside them.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/board_look.dart';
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
// Every catalog board theme, in light and dark app mode. (A skin with its own
// `chrome` looks the same in both; Classic shows Classic Night in dark.)
// ---------------------------------------------------------------------------

final _candidates =
    <(String, BoardSkin, TokenSkin, DiceSkin, BoardLook, Brightness)>[
  for (final (i, item) in CosmeticCatalog.boards.indexed)
    for (final mode in Brightness.values)
      (
        '${String.fromCharCode(65 + i)}${mode == Brightness.dark ? 'd' : ''}'
            '_${item.id}${mode == Brightness.dark ? '_dark' : ''}',
        item.skinFor(mode),
        item.tokenSkin,
        item.diceSkin,
        item.look,
        mode,
      ),
];

// ---------------------------------------------------------------------------
// Fixtures (same mid-game boards as screenshots_test.dart)
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

LudoGame _ludoMidGame() {
  final game = LudoGame(_players4);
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
  game.lastRoll = 4;
  return game;
}

SnakeLadderGame _snlMidGame() {
  final game = SnakeLadderGame(_players4, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 81;
  game.lastRoll = 5;
  return game;
}

// ---------------------------------------------------------------------------
// Surface + fonts (as screenshots_test.dart)
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const Size _phone = Size(360, 800);
final _captureKey = GlobalKey();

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
  Future<ByteData> read(String name) async {
    final bytes = await File('${dir.path}/$name').readAsBytes();
    return ByteData.view(bytes.buffer);
  }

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

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (id, skin, tokens, dice, look, chrome) in _candidates) {
    for (final game in ['ludo', 'snakes']) {
      testWidgets('$id $game', (tester) async {
        debugDisableShadows = false;
        try {
          tester.view.physicalSize = _phone * _dpr;
          tester.view.devicePixelRatio = _dpr;
          const pad = FakeViewPadding(top: 24 * _dpr, bottom: 16 * _dpr);
          tester.view.padding = pad;
          tester.view.viewPadding = pad;
          addTearDown(tester.view.reset);

          final screen = game == 'ludo'
              ? LudoScreen(players: _players4, existingGame: _ludoMidGame())
              : SnakeLadderScreen(
                  players: _players4, existingGame: _snlMidGame());
          await tester.pumpWidget(RepaintBoundary(
            key: _captureKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(chrome,
                  skin: skin, tokens: tokens, dice: dice, look: look),
              home: screen, // the game screens apply SkinChrome themselves
            ),
          ));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          await expectLater(
            find.byKey(_captureKey),
            matchesGoldenFile(
                '../../screenshots/mockups/board_skins/${id}_$game.png'),
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
