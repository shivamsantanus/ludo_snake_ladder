// Every catalog backdrop (F17) on the REAL game screens, light and dark, for
// review (compare with the approved mockups, mockup_background_test.dart).
//
//   flutter test tool/screenshots/backdrop_gallery_test.dart
//   python tool/screenshots/make_skin_sheets.py screenshots/mockups/backdrops
//
// Output: screenshots/mockups/backdrops/<NN>_<id>_<mode>_{ludo,snakes}.png and
// the sheets sheet_ludo.png / sheet_snakes.png (git-ignored). Use it to look
// at a new backdrop before adding it.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const double _dpr = 2.0;
const Size _phone = Size(360, 800);
final _captureKey = GlobalKey();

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
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54; // home stretch
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.captures['p0'] = 2;
  game.captures['p1'] = 1;
  game.currentPlayerIndex = 0;
  return game;
}

SnakeLadderGame _snlMidGame() {
  final game = SnakeLadderGame(_players4, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 81;
  return game;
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

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const items = CosmeticCatalog.backdrops;
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final n = '${i + 1}'.padLeft(2, '0');
    for (final b in Brightness.values.reversed) {
      for (final game in ['ludo', 'snakes']) {
        testWidgets('${item.id} ${b.name} $game', (tester) async {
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
            final board = CosmeticCatalog.board('classic');
            await tester.pumpWidget(SettingsScope(
              settings: SettingsController(),
              child: RepaintBoundary(
                key: _captureKey,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.build(b,
                      skin: board.skinFor(b),
                      tokens: board.tokenSkin,
                      dice: board.diceSkin,
                      backdrop: item.skin),
                  home: screen,
                ),
              ),
            ));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 700));
            final name = '${n}_${item.id.substring(3).replaceAll('-', '_')}'
                '_${b.name}_$game';
            await expectLater(
              find.byKey(_captureKey),
              matchesGoldenFile('../../screenshots/mockups/backdrops/$name.png'),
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
}
