import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/main.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/screens/splash_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// F17 — backdrops behind the game screens, picked in Settings apart from the
// game theme.

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

BackdropSkin _skin(String id) => CosmeticCatalog.backdrop(id).skin;

/// The painter the screen's backdrop layer is drawing with.
BackdropPainter _painter(WidgetTester tester) => tester
    .widget<CustomPaint>(find.descendant(
        of: find.byType(BackdropView), matching: find.byType(CustomPaint)))
    .painter! as BackdropPainter;

void main() {
  group('catalog', () {
    test('ships every round-3 backdrop plus None, with unique ids', () {
      expect(CosmeticCatalog.backdrops.map((b) => b.skin.pattern).toSet(),
          BackdropPattern.values.toSet());
      expect(CosmeticCatalog.backdrops.first.skin, BackdropSkin.plain);
      final ids = CosmeticCatalog.all.map((i) => i.id).toList();
      expect(ids.toSet().length, ids.length,
          reason: 'ids are unique across every cosmetic type');
      for (final b in CosmeticCatalog.backdrops) {
        expect(b.type, CosmeticType.backdrop);
        expect(b.unlock, CosmeticUnlock.free);
      }
    });

    test('the default is doodles, and it is the theme fallback too', () {
      expect(CosmeticCatalog.hasBackdrop(CosmeticCatalog.defaultBackdropId),
          isTrue);
      expect(_skin(CosmeticCatalog.defaultBackdropId), BackdropSkin.standard);
      expect(BackdropSkin.standard.pattern, BackdropPattern.doodles);
      expect(AppTheme.light.extension<BackdropSkin>(), BackdropSkin.standard);
    });

    test('an unknown id falls back to the default', () {
      expect(CosmeticCatalog.backdrop('nope').id,
          CosmeticCatalog.defaultBackdropId);
      expect(CosmeticCatalog.backdrop(null).id,
          CosmeticCatalog.defaultBackdropId);
    });

    test('only walnut and felt force dark panels', () {
      final forced = [
        for (final b in CosmeticCatalog.backdrops)
          if (b.skin.chrome != null) b.id,
      ];
      expect(forced, ['bg-walnut', 'bg-felt']);
      expect(_skin('bg-walnut').chrome, Brightness.dark);
    });
  });

  group('painter', () {
    // Smoke test: every pattern, light and dark, at a phone, a big tablet,
    // a Settings tile and nothing at all, paints without throwing.
    for (final pattern in BackdropPattern.values) {
      for (final dark in [false, true]) {
        test('${pattern.name} (${dark ? 'dark' : 'light'})', () {
          final painter = BackdropPainter(
            pattern: pattern,
            dark: dark,
            top: AppPalette.light.paper,
            bottom: AppPalette.light.paperDeep,
            ink: AppPalette.light.ink,
          );
          for (final size in const [
            Size(360, 800),
            Size(800, 1280),
            Size(140, 112),
            Size.zero,
          ]) {
            final recorder = ui.PictureRecorder();
            painter.paint(Canvas(recorder), size);
            recorder.endRecording().dispose();
          }
          expect(painter.shouldRepaint(painter), isFalse);
        });
      }
    }
  });

  group('GameBackdrop', () {
    Future<Brightness> pumpBackdrop(WidgetTester tester, Brightness app,
        {BackdropSkin backdrop = BackdropSkin.standard,
        BoardSkin skin = BoardSkin.classic}) async {
      late Brightness seen;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(app, skin: skin, backdrop: backdrop),
        home: SkinChrome(
          child: GameBackdrop(
            child: Builder(builder: (context) {
              seen = Theme.of(context).brightness;
              return const SizedBox.expand();
            }),
          ),
        ),
      ));
      // MaterialApp animates a theme change; let it land.
      await tester.pump(const Duration(milliseconds: 400));
      return seen;
    }

    for (final item in CosmeticCatalog.backdrops) {
      testWidgets('${item.id} renders in light and dark', (tester) async {
        for (final b in Brightness.values) {
          await pumpBackdrop(tester, b, backdrop: item.skin);
          expect(tester.takeException(), isNull);
          expect(_painter(tester).pattern, item.skin.pattern);
          expect(_painter(tester).dark, b == Brightness.dark);
        }
      });
    }

    testWidgets('walnut in light mode: light walnut under dark panels',
        (tester) async {
      final seen = await pumpBackdrop(tester, Brightness.light,
          backdrop: _skin('bg-walnut'));
      expect(seen, Brightness.dark, reason: 'header ink must read on walnut');
      expect(_painter(tester).dark, isFalse,
          reason: 'the wood itself keeps the approved light rendering');
    });

    testWidgets('maple and doodles keep the board theme\'s look',
        (tester) async {
      for (final id in ['bg-maple', 'bg-doodles']) {
        final seen =
            await pumpBackdrop(tester, Brightness.light, backdrop: _skin(id));
        expect(seen, Brightness.light, reason: id);
      }
    });

    testWidgets('doodles sit on the theme\'s own table colours',
        (tester) async {
      await pumpBackdrop(tester, Brightness.light, skin: BoardSkin.wood);
      expect(_painter(tester).top, BoardSkin.wood.tableTop);
      expect(_painter(tester).bottom, BoardSkin.wood.tableBottom);
    });

    testWidgets('felt on Neon keeps Neon\'s violet panels', (tester) async {
      late AppPalette palette;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.light,
            skin: BoardSkin.neon, backdrop: _skin('bg-felt')),
        home: SkinChrome(
          child: GameBackdrop(
            child: Builder(builder: (context) {
              palette = context.palette;
              return const SizedBox.expand();
            }),
          ),
        ),
      ));
      expect(palette, AppPalette.neon);
    });

    testWidgets('the Ludo screen paints the equipped backdrop',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.light, backdrop: _skin('bg-felt')),
        home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
      ));
      await tester.pump();
      expect(_painter(tester).pattern, BackdropPattern.felt);
      expect(find.byType(AppBar), findsNothing,
          reason: 'the slim header replaces the Material app bar');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('settings', () {
    test('backdrop and music survive a reload', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SettingsController.load();
      expect(first.backdropId, CosmeticCatalog.defaultBackdropId);
      expect(first.musicEnabled, isTrue);
      first.setBackdropId('bg-walnut');
      first.setMusicEnabled(false);
      await first.pendingSave;

      final second = await SettingsController.load();
      expect(second.backdropId, 'bg-walnut');
      expect(second.backdrop.skin.pattern, BackdropPattern.walnut);
      expect(second.musicEnabled, isFalse);
    });

    test('an unknown saved backdrop falls back to the default', () async {
      SharedPreferences.setMockInitialValues(
          {SettingsController.backdropKey: 'bg-lava'});
      final settings = await SettingsController.load();
      expect(settings.backdropId, CosmeticCatalog.defaultBackdropId);
    });

    test('equipping an unknown id is ignored', () {
      final settings = SettingsController();
      var notified = 0;
      settings.addListener(() => notified++);
      settings.setBackdropId('bg-lava');
      expect(settings.backdropId, CosmeticCatalog.defaultBackdropId);
      settings.setBackdropId('bg-chalk');
      expect(settings.backdropId, 'bg-chalk');
      expect(notified, 1);
    });

    testWidgets('the Background picker equips a backdrop; Music toggles',
        (tester) async {
      final settings = SettingsController();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: SettingsScreen(settings: settings),
      ));
      final felt = find.byKey(const ValueKey('backdrop-bg-felt'));
      // The whole picker is one list item, so it counts as "visible" before
      // this tile is on screen: bring the tile itself into view.
      await tester.scrollUntilVisible(felt, 200);
      await tester.ensureVisible(felt);
      await tester.pump();
      await tester.tap(felt);
      await tester.pump();
      expect(settings.backdropId, 'bg-felt');

      await tester.scrollUntilVisible(find.text('Music'), 200);
      final music = find.descendant(
          of: find.ancestor(of: find.text('Music'), matching: find.byType(Row))
              .first,
          matching: find.byType(Switch));
      await tester.ensureVisible(music);
      await tester.pump();
      await tester.tap(music);
      await tester.pump();
      expect(settings.musicEnabled, isFalse);
    });

    testWidgets('the app carries the scope and the equipped backdrop',
        (tester) async {
      final settings = SettingsController(backdropId: 'bg-constellation');
      await tester.pumpWidget(LudoSnakeLadderApp(settings: settings));
      final context = tester.element(find.byType(SplashScreen));
      expect(SettingsScope.of(context), same(settings));
      expect(Theme.of(context).extension<BackdropSkin>()?.pattern,
          BackdropPattern.constellation);
      // Let the splash hand off (its timers) before the test ends.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
