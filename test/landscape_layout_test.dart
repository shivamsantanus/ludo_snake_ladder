import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/flanked_board.dart';
import 'package:ludo_snake_ladder/widgets/game_header.dart';

// F6 — landscape: the board in the middle at full height, two small cards
// (the compact card at 85%) each side against the board, the ad in the
// header strip. Portrait keeps its column.

const _players = [
  Player(id: 'a', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'b', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'c', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'd', name: 'Dev', color: AppColors.playerBlue),
];

const _landscape = Size(800, 360);
const _portrait = Size(360, 800);

void _phone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
  await tester.pump();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

final _adInHeader = find.descendant(
    of: find.byType(GameHeader), matching: find.byType(BannerAdSlot));

/// Checks the flanked layout around [board]: the ad up in the header, the
/// board as tall as the room, and each card small, against the board, level
/// with its top or bottom edge.
void _expectFlanked(WidgetTester tester, Finder board) {
  expect(find.byType(FlankedBoard), findsOneWidget);
  expect(find.byType(BannerAdSlot), findsOneWidget);
  expect(_adInHeader, findsOneWidget);
  expect(tester.getSize(find.byType(GameHeader)).height,
      GameHeader.stripHeight);

  final b = tester.getRect(board);
  // 360 − 58 header − 12 padding.
  expect(b.height, closeTo(290, 0.5));
  expect(b.width, b.height);
  expect(b.center.dx, closeTo(400, 0.5), reason: 'centred');

  final cards = find.byType(LudoPlayerCard);
  expect(cards, findsNWidgets(4));
  const w = FlankedBoard.cardWidth * FlankedBoard.cardScale;
  const h = LudoPlayerCard.minHeight * FlankedBoard.cardScale;
  for (var i = 0; i < 4; i++) {
    final r = tester.getRect(cards.at(i));
    expect(r.width, closeTo(w, 0.5));
    expect(r.height, closeTo(h, 0.5));
    final left = r.center.dx < b.left;
    expect(left || r.center.dx > b.right, isTrue, reason: 'beside the board');
    expect(left ? b.left - r.right : r.left - b.right, closeTo(14, 0.5),
        reason: 'against the board');
    final top = r.center.dy < b.center.dy;
    expect(top ? r.top : r.bottom, closeTo(top ? b.top : b.bottom, 0.5));
  }
}

void main() {
  group('Ludo', () {
    testWidgets('landscape: board in the middle, cards flank it, ad up top',
        (tester) async {
      _phone(tester, _landscape);
      final game = LudoGame(_players);
      await _open(tester, LudoScreen(players: _players, existingGame: game));
      _expectFlanked(tester, find.byType(LudoBoard));
      await _close(tester);
    });

    testWidgets('landscape: the die in the small card still rolls',
        (tester) async {
      _phone(tester, _landscape);
      final game = LudoGame(_players)
        ..rollRevealDelay = Duration.zero
        ..noMoveLinger = Duration.zero;
      await _open(tester, LudoScreen(players: _players, existingGame: game));
      expect(game.canRoll, isTrue);
      await tester.tap(find.byType(DiceWidget));
      await tester.pump(const Duration(seconds: 2));
      expect(game.lastRoll, isNotNull);
      await _close(tester);
    });

    testWidgets('portrait keeps the column, the ad under the header',
        (tester) async {
      _phone(tester, _portrait);
      final game = LudoGame(_players);
      await _open(tester, LudoScreen(players: _players, existingGame: game));
      expect(find.byType(FlankedBoard), findsNothing);
      expect(find.byType(BannerAdSlot), findsOneWidget);
      expect(_adInHeader, findsNothing);
      expect(tester.getSize(find.byType(GameHeader)).height,
          GameHeader.height);
      // Width-bound board.
      expect(tester.getSize(find.byType(LudoBoard)).width, 360 - 24);
      await _close(tester);
    });

    testWidgets('a near-square screen keeps the portrait column',
        (tester) async {
      _phone(tester, const Size(880, 840));
      final game = LudoGame(_players);
      await _open(tester, LudoScreen(players: _players, existingGame: game));
      expect(find.byType(FlankedBoard), findsNothing);
      await _close(tester);
    });

    testWidgets('a tablet on its side: the board leaves room for the cards',
        (tester) async {
      _phone(tester, const Size(1024, 600));
      final game = LudoGame(_players);
      await _open(tester, LudoScreen(players: _players, existingGame: game));
      expect(find.byType(FlankedBoard), findsOneWidget);
      final b = tester.getRect(find.byType(LudoBoard));
      for (final r in [
        for (var i = 0; i < 4; i++)
          tester.getRect(find.byType(LudoPlayerCard).at(i))
      ]) {
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(1024));
        expect(r.overlaps(b), isFalse);
      }
      await _close(tester);
    });

    testWidgets('landscape results: no ad in the header', (tester) async {
      _phone(tester, _landscape);
      final game = LudoGame(_players.sublist(0, 2));
      for (final t in game.tokens['a']!) {
        t.steps = 57;
      }
      game.winnerId = 'a';
      await _open(tester,
          LudoScreen(players: _players.sublist(0, 2), existingGame: game));
      expect(find.byType(BannerAdSlot), findsNothing);
      expect(tester.getSize(find.byType(GameHeader)).height,
          GameHeader.height);
      await _close(tester);
    });
  });

  group('Snakes & Ladders', () {
    testWidgets('landscape: board in the middle, cards flank it, ad up top',
        (tester) async {
      _phone(tester, _landscape);
      final game = SnakeLadderGame(_players);
      await _open(
          tester, SnakeLadderScreen(players: _players, existingGame: game));
      _expectFlanked(tester, find.byType(SnakeLadderBoardView));
      await _close(tester);
    });

    testWidgets('landscape: the die in the small card still rolls',
        (tester) async {
      _phone(tester, _landscape);
      final game = SnakeLadderGame(_players);
      await _open(
          tester, SnakeLadderScreen(players: _players, existingGame: game));
      await tester.tap(find.byType(DiceWidget));
      await tester.pump(const Duration(seconds: 2));
      expect(game.lastRoll, isNotNull);
      await _close(tester);
    });

    testWidgets('portrait keeps the column', (tester) async {
      _phone(tester, _portrait);
      final game = SnakeLadderGame(_players);
      await _open(
          tester, SnakeLadderScreen(players: _players, existingGame: game));
      expect(find.byType(FlankedBoard), findsNothing);
      expect(_adInHeader, findsNothing);
      expect(tester.getSize(find.byType(SnakeLadderBoardView)).width,
          360 - 24);
      await _close(tester);
    });
  });
}
