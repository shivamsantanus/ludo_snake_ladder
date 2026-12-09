import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/main.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// F2 — token styles + "ready to move" highlights: the catalog, the persisted
// choices (highlight follows the board theme until one is picked), the
// Settings pickers, and the Ludo board drawing the equipped highlight.

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

/// The painter class names used by the movable tokens on screen.
Set<String> _highlightPainters(WidgetTester tester) => {
      for (final paint in tester.widgetList<CustomPaint>(find.descendant(
          of: find.byType(TokenPiece), matching: find.byType(CustomPaint))))
        if (paint.painter != null) paint.painter.runtimeType.toString(),
    };

/// A Ludo board on a theme carrying [highlight], with red token 0 movable.
Widget _board(LudoGame game, TokenHighlight highlight,
        {void Function(LudoToken)? onTap}) =>
    MaterialApp(
      theme: AppTheme.build(Brightness.light,
          tokens: TokenSkin(highlight: highlight)),
      home: Scaffold(
        body: LudoBoard(game: game, onTokenTap: onTap ?? (_) {}),
      ),
    );

LudoGame _gameWithMovableToken() {
  final game = LudoGame(_players)..lastRoll = 6;
  game.movableTokens = [game.tokens['a']![0]];
  return game;
}

void main() {
  group('catalog', () {
    test('token styles and highlights are typed, unique and free', () {
      for (final t in CosmeticCatalog.tokens) {
        expect(t.type, CosmeticType.token);
      }
      for (final h in CosmeticCatalog.highlights) {
        expect(h.type, CosmeticType.highlight);
      }
      expect(CosmeticCatalog.highlights.map((h) => h.highlight).toSet(),
          TokenHighlight.values.toSet(),
          reason: 'every highlight the board can draw is in the catalog');
      final ids = CosmeticCatalog.all.map((i) => i.id).toList();
      expect(ids.toSet().length, ids.length,
          reason: 'ids are unique across every type (F11 owns one set)');
      for (final item in CosmeticCatalog.all) {
        expect(item.unlock, CosmeticUnlock.free);
      }
    });

    test('every board theme names a real highlight; Classic keeps Lift', () {
      for (final b in CosmeticCatalog.boards) {
        expect(CosmeticCatalog.hasHighlight(b.highlightId), isTrue,
            reason: b.id);
      }
      expect(CosmeticCatalog.board('classic').highlightId, 'lift');
    });

    test('unknown ids fall back to the defaults', () {
      expect(CosmeticCatalog.token('nope').id, CosmeticCatalog.defaultTokenId);
      expect(CosmeticCatalog.highlight(null).id, 'lift');
      expect(CosmeticCatalog.hasToken('nope'), isFalse);
      expect(CosmeticCatalog.hasHighlight('ping'), isTrue);
    });
  });

  group('settings', () {
    test('the highlight follows the board theme until one is picked', () {
      final settings = SettingsController();
      expect(settings.highlightId, isNull);
      expect(settings.highlight.id, 'lift');

      settings.setBoardThemeId('neon');
      expect(settings.highlight.id, CosmeticCatalog.board('neon').highlightId);

      settings.setHighlightId('sweep');
      expect(settings.highlight.id, 'sweep');
      settings.setBoardThemeId('ocean'); // a picked one overrides every theme
      expect(settings.highlight.id, 'sweep');
      expect(settings.tokenSkin.highlight, TokenHighlight.sweep);

      settings.setHighlightId(null); // back to "Match theme"
      expect(settings.highlight.id, CosmeticCatalog.board('ocean').highlightId);
    });

    test('unknown ids are ignored; equal ones do not notify', () {
      final settings = SettingsController();
      var notified = 0;
      settings.addListener(() => notified++);
      settings.setHighlightId('no-such-highlight');
      settings.setTokenStyleId('no-such-style');
      settings.setTokenStyleId(CosmeticCatalog.defaultTokenId);
      settings.setHighlightId(null);
      expect(notified, 0);
      expect(settings.tokenStyleId, CosmeticCatalog.defaultTokenId);
      expect(settings.highlightId, isNull);
    });

    test('choices survive a reload, and "Match theme" clears the key',
        () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SettingsController.load();
      first.setHighlightId('ping');
      first.setTokenStyleId(CosmeticCatalog.defaultTokenId);
      await first.pendingSave;
      expect((await SettingsController.load()).highlightId, 'ping');

      first.setHighlightId(null);
      await first.pendingSave;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(SettingsController.highlightKey), isFalse);
      expect((await SettingsController.load()).highlightId, isNull);
    });

    test('saved ids that no longer exist load as the defaults', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.tokenStyleKey: 'retired-style',
        SettingsController.highlightKey: 'retired-highlight',
      });
      final settings = await SettingsController.load();
      expect(settings.tokenStyleId, CosmeticCatalog.defaultTokenId);
      expect(settings.highlightId, isNull);
    });
  });

  testWidgets('the app theme carries the token look in both modes',
      (tester) async {
    final settings = SettingsController(boardThemeId: 'neon');
    await tester.pumpWidget(LudoSnakeLadderApp(settings: settings));
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    final neonOwn =
        CosmeticCatalog.highlight(CosmeticCatalog.board('neon').highlightId);
    expect(app().theme!.extension<TokenSkin>()!.highlight, neonOwn.highlight);
    expect(
        app().darkTheme!.extension<TokenSkin>()!.highlight, neonOwn.highlight);

    settings.setHighlightId('pointer');
    await tester.pump();
    expect(app().theme!.extension<TokenSkin>()!.highlight,
        TokenHighlight.pointer);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a skin that forces the screen dark keeps the token look',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.light,
          skin: BoardSkin.neon,
          tokens: const TokenSkin(highlight: TokenHighlight.ping)),
      home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
    ));
    await tester.pump();
    final theme = Theme.of(tester.element(find.byType(LudoBoard)));
    expect(theme.brightness, Brightness.dark); // SkinChrome rebuilt the theme
    expect(theme.extension<TokenSkin>()!.highlight, TokenHighlight.ping);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Settings lists the token pickers and equips a tapped highlight',
      (tester) async {
    final settings = SettingsController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SettingsScreen(settings: settings),
    ));

    final list = find.byType(Scrollable).first;
    final ping = find.byKey(const ValueKey('highlight-ping'));
    await tester.scrollUntilVisible(ping, 200, scrollable: list);
    expect(find.text('Tokens'), findsOneWidget);
    for (final t in CosmeticCatalog.tokens) {
      expect(find.byKey(ValueKey('token-style-${t.id}')), findsOneWidget);
    }
    for (final h in CosmeticCatalog.highlights) {
      expect(find.byKey(ValueKey('highlight-${h.id}')), findsOneWidget);
    }

    await tester.ensureVisible(ping);
    await tester.pump();
    await tester.tap(ping);
    await tester.pump();
    expect(settings.highlightId, 'ping');

    final match = find.byKey(const ValueKey('highlight-theme'));
    await tester.ensureVisible(match);
    await tester.pump();
    await tester.tap(match);
    await tester.pump();
    expect(settings.highlightId, isNull);

    await tester.pumpWidget(const SizedBox());
  });

  test('highlight strokes are deep on light tracks, light on dark ones', () {
    const red = Color(0xFFE53935);
    for (final b in CosmeticCatalog.boards) {
      for (final mode in Brightness.values) {
        final skin = b.skinFor(mode);
        final ink = TokenPiece.inkFor(red, skin.ludoTrack);
        final trackIsDark = skin.ludoTrack.computeLuminance() < 0.2;
        expect(ink.computeLuminance() > red.computeLuminance(), trackIsDark,
            reason: '${b.id} (${mode.name})');
      }
    }
    expect(BoardSkin.neon.ludoTrack.computeLuminance() < 0.2, isTrue);
    expect(BoardSkin.classicNight.ludoTrack.computeLuminance() < 0.2, isTrue);
    expect(BoardSkin.classic.ludoTrack.computeLuminance() < 0.2, isFalse);
  });

  group('Ludo board', () {
    for (final highlight in TokenHighlight.values) {
      testWidgets('draws the ${highlight.name} highlight on movable tokens',
          (tester) async {
        LudoToken? tapped;
        await tester.pumpWidget(_board(_gameWithMovableToken(), highlight,
            onTap: (t) => tapped = t));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        expect(
          _highlightPainters(tester),
          contains(highlight == TokenHighlight.lift
              ? '_LandingRingPainter'
              : '_HighlightPainter'),
        );
        // It loops while the token waits to be picked.
        expect(tester.binding.hasScheduledFrame, isTrue);

        await tester.tap(find.byKey(const ValueKey('red-0')));
        expect(tapped?.id, 0);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('no highlight once nothing is movable', (tester) async {
      final game = _gameWithMovableToken();
      await tester.pumpWidget(_board(game, TokenHighlight.glow));
      await tester.pump(const Duration(milliseconds: 400));
      game.movableTokens = [];
      await tester.pumpWidget(_board(game, TokenHighlight.glow));
      await tester.pump(const Duration(milliseconds: 400)); // box shrinks
      expect(_highlightPainters(tester), isEmpty);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('changing the equipped highlight mid-turn swaps it',
        (tester) async {
      final game = _gameWithMovableToken();
      await tester.pumpWidget(_board(game, TokenHighlight.lift));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_highlightPainters(tester), contains('_LandingRingPainter'));

      await tester.pumpWidget(_board(game, TokenHighlight.sweep));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_highlightPainters(tester), contains('_HighlightPainter'));
      expect(_highlightPainters(tester), isNot(contains('_LandingRingPainter')));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
