import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/banner_ad_slot.dart';

// F17 — Ludo: captures per player, and player cards that grow into a tall
// phone's spare room (68 → 96), showing token slots + a captures tag.

int _seedForFirstRoll(int target) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == target) return s;
  }
  throw StateError('no seed produced a first roll of $target');
}

const _players = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

/// Red's token at steps 5 rolls a 3 onto shared cell 7 (not safe), where
/// yellow's token (steps 34: 26 + 33 = 59 → cell 7) sits. (2 players sit on
/// opposite corners: red and yellow.)
LudoGame _captureSetup() {
  final game = LudoGame(_players, dice: Dice(seed: _seedForFirstRoll(3)))
    ..rollRevealDelay = Duration.zero
    ..stepDelay = Duration.zero
    ..captureDelay = Duration.zero;
  game.tokens['a']![0].steps = 5;
  game.tokens['b']![0].steps = 34;
  return game;
}

final _redCard = find.byKey(const ValueKey('ludo-card-red'));

void _phone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _openScreen(WidgetTester tester, LudoGame game) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: LudoScreen(players: _players, existingGame: game),
  ));
  await tester.pump();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('captures', () {
    testWidgets('a capture counts for the capturer', (tester) async {
      final game = _captureSetup();
      expect(game.captures, {'a': 0, 'b': 0});
      await tester.pumpWidget(const SizedBox());
      game.rollDice();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(game.tokens['b']![0].isInYard, isTrue, reason: 'knocked out');
      expect(game.captures, {'a': 1, 'b': 0});
      game.dispose();
    });

    testWidgets('saved with the game, cleared by a rematch', (tester) async {
      final game = _captureSetup();
      await tester.pumpWidget(const SizedBox());
      game.rollDice();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final restored = LudoGame.fromJson(_players, game.toJson());
      expect(restored.captures, {'a': 1, 'b': 0});

      game.reset();
      expect(game.captures, {'a': 0, 'b': 0});
      game.dispose();
      restored.dispose();
    });

    test('an older save without captures starts every count at 0', () {
      final json = LudoGame(_players).toJson()..remove('captures');
      expect(LudoGame.fromJson(_players, json).captures, {'a': 0, 'b': 0});
    });

    test('tokensInPlay counts tokens out of the yard and not home', () {
      final game = LudoGame(_players);
      game.tokens['a']![0].steps = 12;
      game.tokens['a']![1].steps = 57; // home
      game.tokens['a']![2].steps = 54; // home stretch
      expect(game.tokensInPlay('a'), 2);
      expect(game.tokensHome('a'), 1);
      expect(game.tokensInPlay('b'), 0);
    });
  });

  group('card', () {
    Future<void> pumpCard(WidgetTester tester, double height) =>
        tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: LudoPlayerCard(
                  name: 'Asha',
                  isBot: false,
                  color: Colors.red,
                  active: false,
                  dieOnRight: true,
                  tokensHome: 1,
                  tokensInPlay: 2,
                  captures: 3,
                  height: height,
                ),
              ),
            ),
          ),
        ));

    testWidgets('compact below 84: home dots, no slots', (tester) async {
      await pumpCard(tester, LudoPlayerCard.minHeight);
      expect(find.byKey(const ValueKey('ludo-card-slots')), findsNothing);
      expect(tester.getSize(find.byType(LudoPlayerCard)).height,
          LudoPlayerCard.minHeight);
    });

    testWidgets('rich from 84: token slots and the captures tag',
        (tester) async {
      await pumpCard(tester, LudoPlayerCard.maxHeight);
      expect(find.byKey(const ValueKey('ludo-card-slots')), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('ludo-card-captures')),
              matching: find.text('3')),
          findsOneWidget);
      // One ticked slot per token home.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(tester.getSize(find.byType(LudoPlayerCard)).height,
          LudoPlayerCard.maxHeight);
      expect(tester.takeException(), isNull);
    });

    test('the die grows with a rich card', () {
      expect(LudoPlayerCard.dieSizeFor(LudoPlayerCard.minHeight),
          LudoPlayerCard.dieSize);
      expect(LudoPlayerCard.dieSizeFor(LudoPlayerCard.maxHeight),
          LudoPlayerCard.richDieSize);
    });
  });

  group('screen layout', () {
    testWidgets('a tall phone: cards grow to 96, the stack is centred (F18)',
        (tester) async {
      _phone(tester, const Size(360, 800));
      await _openScreen(tester, LudoGame(_players));
      expect(tester.getSize(_redCard).height, LudoPlayerCard.maxHeight);
      expect(find.byKey(const ValueKey('ludo-card-slots')), findsNWidgets(2));
      // Centred: the room left over is split above and below. Asha (red,
      // this phone's player) is under the board, Ben above it.
      final adBottom = tester.getBottomLeft(find.byType(BannerAdSlot)).dy;
      final above = tester
              .getTopLeft(find.byKey(const ValueKey('ludo-card-yellow')))
              .dy -
          adBottom;
      final below = 800 - tester.getBottomLeft(_redCard).dy;
      expect(above, closeTo(below, 0.01));
      expect(above, greaterThan(6), reason: 'not pinned under the ad');
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('a short phone: compact 68 cards, the board shrinks',
        (tester) async {
      _phone(tester, const Size(360, 600));
      await _openScreen(tester, LudoGame(_players));
      expect(tester.getSize(_redCard).height, LudoPlayerCard.minHeight);
      expect(find.byKey(const ValueKey('ludo-card-slots')), findsNothing);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('the card shows the capture count', (tester) async {
      _phone(tester, const Size(360, 800));
      final game = LudoGame(_players)..captures['a'] = 2;
      await _openScreen(tester, game);
      expect(
          find.descendant(
              of: find.descendant(
                  of: _redCard,
                  matching: find.byKey(const ValueKey('ludo-card-captures'))),
              matching: find.text('2')),
          findsOneWidget);
      await _close(tester);
    });
  });
}
