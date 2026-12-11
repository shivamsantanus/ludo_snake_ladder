import 'package:flutter/material.dart';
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
import 'package:ludo_snake_ladder/main.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// F1 — board themes: the cosmetic catalog, the persisted choice, the Settings
// picker, and both game screens painting with the chosen skin.

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

/// The theme a widget found by [finder] actually sees.
ThemeData _themeAt(WidgetTester tester, Finder finder) =>
    Theme.of(tester.element(finder));

Future<void> _disposeScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('catalog', () {
    test('board ids are unique, typed, and all free for now', () {
      final ids = CosmeticCatalog.boards.map((b) => b.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, containsAll(['classic', 'wood', 'neon', 'candy', 'ocean']));
      for (final item in CosmeticCatalog.all) {
        expect(item.unlock, CosmeticUnlock.free);
        expect(item.price, 0);
      }
      for (final b in CosmeticCatalog.boards) {
        expect(b.type, CosmeticType.board);
      }
    });

    test('unknown or missing ids fall back to the default board', () {
      expect(CosmeticCatalog.board('no-such-theme').id, 'classic');
      expect(CosmeticCatalog.board(null).id, 'classic');
      expect(CosmeticCatalog.hasBoard('neon'), isTrue);
      expect(CosmeticCatalog.hasBoard('no-such-theme'), isFalse);
    });

    test('Classic turns to Classic Night in dark mode; others stay put', () {
      final classic = CosmeticCatalog.board('classic');
      expect(classic.skinFor(Brightness.light), BoardSkin.classic);
      expect(classic.skinFor(Brightness.dark), BoardSkin.classicNight);
      final wood = CosmeticCatalog.board('wood');
      expect(wood.skinFor(Brightness.dark), BoardSkin.wood);
    });
  });

  group('settings', () {
    test('defaults to classic; equips known ids, ignores unknown ones', () {
      final settings = SettingsController();
      var notified = 0;
      settings.addListener(() => notified++);
      expect(settings.boardThemeId, 'classic');

      settings.setBoardThemeId('neon');
      expect(settings.boardThemeId, 'neon');
      expect(settings.boardTheme.skin, BoardSkin.neon);
      expect(notified, 1);

      settings.setBoardThemeId('neon'); // same: no notify
      settings.setBoardThemeId('no-such-theme'); // unknown: ignored
      expect(settings.boardThemeId, 'neon');
      expect(notified, 1);
    });

    test('the choice survives a reload', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SettingsController.load();
      first.setBoardThemeId('wood');
      await first.pendingSave;

      final second = await SettingsController.load();
      expect(second.boardThemeId, 'wood');
    });

    test('a saved id that no longer exists loads as classic', () async {
      SharedPreferences.setMockInitialValues(
          {SettingsController.boardThemeKey: 'retired-theme'});
      final settings = await SettingsController.load();
      expect(settings.boardThemeId, 'classic');
    });
  });

  testWidgets('the app theme carries the equipped skin for each mode',
      (tester) async {
    final settings = SettingsController(boardThemeId: 'classic');
    await tester.pumpWidget(LudoSnakeLadderApp(settings: settings));
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().theme!.extension<BoardSkin>(), BoardSkin.classic);
    expect(app().darkTheme!.extension<BoardSkin>(), BoardSkin.classicNight);

    settings.setBoardThemeId('candy');
    await tester.pump();
    expect(app().theme!.extension<BoardSkin>(), BoardSkin.candy);
    expect(app().darkTheme!.extension<BoardSkin>(), BoardSkin.candy);

    // Let the splash hand-off and home intro run out.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 3));
    await _disposeScreen(tester);
  });

  testWidgets('Settings lists every board theme and equips a tapped one',
      (tester) async {
    final settings = SettingsController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SettingsScreen(settings: settings),
    ));

    expect(find.text('Game theme'), findsOneWidget);
    for (final b in CosmeticCatalog.boards) {
      expect(find.byKey(ValueKey('board-theme-${b.id}')), findsOneWidget);
    }

    final neon = find.byKey(const ValueKey('board-theme-neon'));
    await tester.ensureVisible(neon);
    await tester.tap(neon);
    await tester.pump();
    expect(settings.boardThemeId, 'neon');
  });

  group('game screens', () {
    testWidgets('Ludo paints with the skin, and Neon makes its screen dark',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.light, skin: BoardSkin.neon),
        home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
      ));
      await tester.pump();

      final board = find.byType(LudoBoard);
      expect(_themeAt(tester, board).extension<BoardSkin>(), BoardSkin.neon);
      expect(_themeAt(tester, board).brightness, Brightness.dark);
      await _disposeScreen(tester);
    });

    for (final mode in Brightness.values) {
      testWidgets('Neon recolours the game chrome violet (app $mode)',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.build(mode, skin: BoardSkin.neon),
          home: SnakeLadderScreen(
            players: _players,
            existingGame:
                SnakeLadderGame(_players, layout: BoardLayout.classic()),
          ),
        ));
        await tester.pump();

        final theme = _themeAt(tester, find.byType(SnakeLadderBoardView));
        expect(theme.brightness, Brightness.dark);
        expect(theme.extension<AppPalette>(), AppPalette.neon);
        expect(theme.scaffoldBackgroundColor, AppPalette.neon.paper);
        await _disposeScreen(tester);
      });
    }

    testWidgets('Classic Night keeps the stock dark chrome', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.dark,
            skin: BoardSkin.classicNight),
        home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
      ));
      await tester.pump();
      final theme = _themeAt(tester, find.byType(LudoBoard));
      expect(theme.extension<AppPalette>(), AppPalette.dark);
      expect(theme.extension<BoardSkin>(), BoardSkin.classicNight);
      await _disposeScreen(tester);
    });

    testWidgets('Classic follows the app mode', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.light),
        home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
      ));
      await tester.pump();
      expect(_themeAt(tester, find.byType(LudoBoard)).brightness,
          Brightness.light);
      await _disposeScreen(tester);
    });

    testWidgets('Snakes & Ladders: Wood keeps its screen light in dark mode',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.dark, skin: BoardSkin.wood),
        home: SnakeLadderScreen(
          players: _players,
          existingGame:
              SnakeLadderGame(_players, layout: BoardLayout.classic()),
        ),
      ));
      await tester.pump();

      final board = find.byType(SnakeLadderBoardView);
      expect(_themeAt(tester, board).extension<BoardSkin>(), BoardSkin.wood);
      expect(_themeAt(tester, board).brightness, Brightness.light);
      await _disposeScreen(tester);
    });
  });
}
