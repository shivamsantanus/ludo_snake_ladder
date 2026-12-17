import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/cosmetics/board_look.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/move_effects.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_surface.dart';
import 'package:ludo_snake_ladder/widgets/still_paint.dart';

// F21 (each theme's own snakes and ladders) and F22 (its board surface, frame
// and small move effects). The effects belong to the theme: no setting, and
// never any extra waiting.

const _players = [
  Player(id: 'a', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'b', name: 'Ben', color: AppColors.playerGreen),
];

/// Ladder 5 → 26 and snake 43 → 17.
const _layout = BoardLayout(snakes: {43: 17}, ladders: {5: 26});

ThemeData _theme(BoardThemeItem item) => AppTheme.build(Brightness.light,
    skin: item.skinFor(Brightness.light),
    tokens: item.tokenSkin,
    dice: item.diceSkin,
    look: item.look);

/// What the board's effects are doing.
MoveFx _fx(WidgetTester tester) =>
    tester.widget<MoveFxLayer>(find.byType(MoveFxLayer).first).fx;

Widget _app(BoardThemeItem item, Widget board, {bool still = false}) =>
    MaterialApp(
      theme: _theme(item),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(child: SizedBox.square(dimension: 300, child: board)),
      ),
    );

Future<void> _snakes(WidgetTester tester, BoardThemeItem item, int at,
        {bool still = false, Duration? time}) =>
    tester.pumpWidget(_app(
      item,
      SnakeLadderBoardView(
        positions: {'a': at, 'b': 30},
        players: _players,
        snakes: _layout.snakes,
        ladders: _layout.ladders,
        movingId: 'a',
        ladderDuration: time ?? const Duration(milliseconds: 710),
        snakeDuration: time ?? const Duration(milliseconds: 1150),
      ),
      still: still,
    ));

Future<LudoGame> _ludo(WidgetTester tester, BoardThemeItem item,
    {bool still = false}) async {
  final game = LudoGame(_players);
  game.tokens['b']![0].steps = 22; // across the board from its yard
  await tester.pumpWidget(_app(
    item,
    ListenableBuilder(
      listenable: game,
      builder: (_, __) => LudoBoard(game: game, onTokenTap: (_) {}),
    ),
    still: still,
  ));
  return game;
}

/// Sends Ben's token home, as the engine does mid-move.
void _capture(LudoGame game) {
  game.isAnimating = true;
  game.tokens['b']![0].steps = 0;
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  game.notifyListeners();
}

Finder get _victim => find.descendant(
    of: find.byKey(const ValueKey('yellow-0')),
    matching: find.byType(TokenPiece));

double _victimOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
        find.ancestor(of: _victim, matching: find.byType(Opacity)).first)
    .opacity;

void main() {
  group('the theme carries it all', () {
    test('every theme has its own pieces, effects and surface', () {
      final looks = CosmeticCatalog.boards.map((b) => b.look).toList();
      expect(looks.map((l) => l.effects).toSet(), hasLength(looks.length));
      final pairs = [for (final l in looks) ...l.pairs];
      expect(pairs, hasLength(15));
      expect(pairs.map((p) => p.snake).toSet(), hasLength(15));
      expect(pairs.map((p) => p.ladder).toSet(), hasLength(15));
      expect({
        for (final b in CosmeticCatalog.boards)
          for (final mode in Brightness.values) b.skinFor(mode).surface,
      }, BoardSurface.values.toSet());
    });

    test('a board always wears the same pair; new boards vary', () {
      final seen = <SnakeLadderPair>{};
      for (var seed = 0; seed < 60; seed++) {
        final (:snakes, :ladders) = (
          snakes: {43 + seed % 20: 17, 90: 12 + seed ~/ 3},
          ladders: {5: 26 + seed % 7},
        );
        final pair = BoardLook.ocean.pairFor(snakes, ladders);
        seen.add(pair);
        // The same board saved and loaded, or built on another phone.
        expect(
            BoardLook.ocean.pairFor(
                Map.fromEntries(snakes.entries.toList().reversed),
                Map.of(ladders)),
            same(pair));
      }
      expect(seen, BoardLook.ocean.pairs.toSet());
    });

    testWidgets('it survives the game screens rebuilding the theme',
        (tester) async {
      late BoardLook chrome, backdrop;
      await tester.pumpWidget(MaterialApp(
        theme: _theme(CosmeticCatalog.board('ocean')),
        home: SkinChrome(
          child: Builder(builder: (context) {
            chrome = context.boardLook;
            return GameBackdrop(
              child: Builder(builder: (context) {
                backdrop = context.boardLook;
                return const SizedBox();
              }),
            );
          }),
        ),
      ));
      expect(chrome, BoardLook.ocean);
      expect(backdrop, BoardLook.ocean);
    });
  });

  group('small effects', () {
    for (final item in CosmeticCatalog.boards) {
      testWidgets('${item.id}: a capture, a bite and a climb each play one',
          (tester) async {
        final game = await _ludo(tester, item);
        expect(_fx(tester).playing, isFalse);
        _capture(game);
        await tester.pump();
        expect(_fx(tester).playing, isTrue);
        for (var i = 0; i < 24; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(_fx(tester).playing, isFalse, reason: 'and then it stops');
        expect(_victimOpacity(tester), 1);

        for (final (from, to) in const [(43, 17), (5, 26)]) {
          await tester.pumpWidget(const SizedBox());
          await _snakes(tester, item, from);
          expect(_fx(tester).playing, isFalse);
          await _snakes(tester, item, to);
          expect(_fx(tester).playing, isTrue, reason: '$from to $to');
          for (var i = 0; i < 28; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          expect(_fx(tester).playing, isFalse);
        }
        await tester.pumpWidget(const SizedBox());
        game.dispose();
      });
    }

    testWidgets('a plain step or a token setting off plays nothing',
        (tester) async {
      final wood = CosmeticCatalog.board('wood');
      await _snakes(tester, wood, 3);
      await _snakes(tester, wood, 4);
      expect(_fx(tester).playing, isFalse);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('with animations removed, or no time, nothing plays',
        (tester) async {
      final ocean = CosmeticCatalog.board('ocean');
      final game = await _ludo(tester, ocean, still: true);
      _capture(game);
      await tester.pump();
      expect(_fx(tester).playing, isFalse);
      expect(_victimOpacity(tester), 1, reason: 'home, and in sight');

      for (final (from, to) in const [(43, 17), (5, 26)]) {
        await tester.pumpWidget(const SizedBox());
        await _snakes(tester, ocean, from, still: true);
        await _snakes(tester, ocean, to, still: true);
        expect(_fx(tester).playing, isFalse);

        await tester.pumpWidget(const SizedBox());
        await _snakes(tester, ocean, from, time: Duration.zero);
        await _snakes(tester, ocean, to, time: Duration.zero);
        expect(_fx(tester).playing, isFalse);
      }
      await tester.pumpWidget(const SizedBox());
      game.dispose();
    });

    testWidgets('a hit stays inside its square and the ones beside it',
        (tester) async {
      const cell = 24;
      for (final look in MoveEffects.values) {
        for (final ms in [60, 150, 300, 500, 800, 1100]) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          for (final front in [false, true]) {
            look.paintHit(canvas, const Offset(2.5, 2.5), cell.toDouble(),
                ms / 1000, Colors.red,
                front: front);
          }
          await tester.runAsync(() async {
            const n = cell * 5;
            final image = await recorder.endRecording().toImage(n, n);
            final px = (await image.toByteData())!;
            image.dispose();
            for (var y = 0; y < n; y++) {
              for (var x = 0; x < n; x++) {
                final near =
                    x >= cell && x < 4 * cell && y >= cell && y < 4 * cell;
                final alpha = px.getUint8((y * n + x) * 4 + 3);
                if (!near) {
                  expect(alpha, 0, reason: '$look at $ms ms, ($x, $y)');
                }
              }
            }
          });
        }
      }
    });
  });

  group('how a captured token goes home', () {
    Future<void> check(
        WidgetTester tester, String id, Map<int, double> opacityAt) async {
      final game = await _ludo(tester, CosmeticCatalog.board(id));
      final hit = tester.getCenter(_victim);
      _capture(game);
      await tester.pump();
      var now = 0;
      for (final MapEntry(key: ms, value: opacity) in opacityAt.entries) {
        await tester.pump(Duration(milliseconds: ms - now));
        now = ms;
        expect(_victimOpacity(tester), closeTo(opacity, 0.02),
            reason: '$id at $ms ms');
        final moved = (tester.getCenter(_victim) - hit).distance > 60;
        if (opacity > 0) expect(moved, ms > 360, reason: '$id at $ms ms');
      }
      // Home when the engine says so: the turn is no longer than before.
      await tester.pump(game.captureDelay - Duration(milliseconds: now));
      expect(_victimOpacity(tester), 1);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
      game.dispose();
    }

    testWidgets('Ocean: it sinks, and surfaces at home', (tester) async {
      await check(tester, 'ocean', {100: 0.5, 300: 0, 600: 1});
    });

    testWidgets('Neon: it flickers out, and back in at home', (tester) async {
      await check(tester, 'neon', {40: 0.5, 300: 0, 700: 0.88});
    });

    testWidgets('the others: it flies, in sight all the way', (tester) async {
      for (final id in ['classic', 'wood', 'candy']) {
        await check(tester, id, {60: 1, 700: 1});
      }
    });
  });

  testWidgets('the board is painted once, then shown as a picture',
      (tester) async {
    final paints = <CustomPainter>[];
    Widget board(_CountingPainter painter) => Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
              child: StillPaint(painter: painter, size: const Size(40, 40))),
        );
    Future<void> settle() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      await tester.pump();
    }

    CustomPainter? shown() => tester
        .widget<CustomPaint>(find.descendant(
            of: find.byType(StillPaint), matching: find.byType(CustomPaint)))
        .painter;

    final first = _CountingPainter(1, paints);
    await tester.pumpWidget(board(first));
    expect(shown(), first, reason: 'never an empty frame');
    await settle();
    expect(shown(), isNot(isA<_CountingPainter>()));
    final before = paints.length;
    await tester.pumpWidget(board(_CountingPainter(1, paints)));
    await tester.pump();
    expect(paints, hasLength(before), reason: 'the same board: no new work');

    final second = _CountingPainter(2, paints);
    await tester.pumpWidget(board(second));
    expect(shown(), second, reason: 'a new board shows at once');
    await settle();
    expect(shown(), isNot(isA<_CountingPainter>()));
  });
}

class _CountingPainter extends CustomPainter {
  final int id;
  final List<CustomPainter> log;
  _CountingPainter(this.id, this.log);

  @override
  void paint(Canvas canvas, Size size) => log.add(this);

  @override
  bool shouldRepaint(_CountingPainter old) => old.id != id;
}
