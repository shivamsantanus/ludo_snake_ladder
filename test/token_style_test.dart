import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/cosmetics/token_previews.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/cosmetics/token_styles.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/main.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// F2 — a theme bundles board + token design + "ready to move" highlight: the
// catalog bundles, the app theme carrying them, Settings' pieces strip, and
// the boards drawing the equipped token style and highlight.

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
    test('every theme bundles a token design and a highlight', () {
      final classic = CosmeticCatalog.board('classic');
      expect(classic.tokenStyle, TokenStyle.classic);
      expect(classic.highlight, TokenHighlight.lift);

      final neon = CosmeticCatalog.board('neon');
      expect(neon.tokenStyle, isA<NeonTokenStyle>());
      expect(neon.highlight, TokenHighlight.glow);

      expect(CosmeticCatalog.board('wood').highlight, TokenHighlight.dashed);
      expect(CosmeticCatalog.board('ocean').highlight, TokenHighlight.ping);
      expect(CosmeticCatalog.board('candy').tokenStyle, isA<GemTokenStyle>());
      expect(CosmeticCatalog.board('candy').highlight, TokenHighlight.dashed);
      // Sweep is kept for a future theme (F15): no theme uses it yet.
      expect(CosmeticCatalog.boards.map((b) => b.highlight),
          isNot(contains(TokenHighlight.sweep)));

      for (final b in CosmeticCatalog.boards) {
        expect(b.tokenSkin,
            TokenSkin(style: b.tokenStyle, highlight: b.highlight));
      }
    });
  });

  test('the equipped theme sets the pieces; nothing else is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    expect(settings.tokenSkin, CosmeticCatalog.board('classic').tokenSkin);

    settings.setBoardThemeId('neon');
    expect(settings.tokenSkin, CosmeticCatalog.board('neon').tokenSkin);
    await settings.pendingSave;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {SettingsController.boardThemeKey});
  });

  testWidgets('the app theme carries the theme\'s pieces in both modes',
      (tester) async {
    final settings = SettingsController(boardThemeId: 'neon');
    await tester.pumpWidget(LudoSnakeLadderApp(settings: settings));
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    final neon = CosmeticCatalog.board('neon').tokenSkin;
    expect(app().theme!.extension<TokenSkin>(), neon);
    expect(app().darkTheme!.extension<TokenSkin>(), neon);

    settings.setBoardThemeId('ocean');
    await tester.pump();
    expect(app().theme!.extension<TokenSkin>()!.highlight, TokenHighlight.ping);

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
          tokens: CosmeticCatalog.board('neon').tokenSkin),
      home: LudoScreen(players: _players, existingGame: LudoGame(_players)),
    ));
    await tester.pump();
    final theme = Theme.of(tester.element(find.byType(LudoBoard)));
    expect(theme.brightness, Brightness.dark); // SkinChrome rebuilt the theme
    expect(theme.extension<TokenSkin>(), CosmeticCatalog.board('neon').tokenSkin);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final style in [const GemTokenStyle(), const NeonTokenStyle()]) {
    testWidgets('both boards draw ${style.runtimeType} pieces', (tester) async {
      final skin = TokenSkin(style: style, highlight: TokenHighlight.glow);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(Brightness.light, tokens: skin),
        home: Scaffold(
          body: Column(children: [
            Expanded(
              child: LudoBoard(
                  game: _gameWithMovableToken(), onTokenTap: (_) {}),
            ),
            const Expanded(
              child: SnakeLadderBoardView(
                positions: {'a': 12, 'b': 12},
                players: _players,
                snakes: {},
                ladders: {},
              ),
            ),
          ]),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      // The classic star icon is gone: the style paints its own pieces.
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Settings shows the equipped theme\'s pieces and swaps them',
      (tester) async {
    final settings = SettingsController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SettingsScreen(settings: settings),
    ));
    final list = find.byType(Scrollable).first;
    final pieces = find.byKey(const ValueKey('theme-pieces-highlight'));
    await tester.scrollUntilVisible(pieces, 200, scrollable: list);
    expect(find.text('Classic pieces'), findsOneWidget);
    // No separate token or highlight pickers: the theme is the only choice.
    expect(find.text('Tokens'), findsOneWidget); // the strip's caption only
    expect(find.byKey(const ValueKey('highlight-theme')), findsNothing);

    final neon = find.byKey(const ValueKey('board-theme-neon'));
    await tester.ensureVisible(neon);
    await tester.pump();
    await tester.tap(neon);
    await tester.pump();
    expect(settings.boardThemeId, 'neon');
    expect(find.text('Neon pieces'), findsOneWidget);
    final preview =
        tester.widget<HighlightPreview>(find.byType(HighlightPreview));
    expect(preview.highlight, TokenHighlight.glow);
    expect(preview.style, isA<NeonTokenStyle>());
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
