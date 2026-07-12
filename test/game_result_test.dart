import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

const _players = [
  Player(id: 'p0', name: 'Alice', color: Colors.red),
  Player(id: 'p1', name: 'Bob', color: Colors.green),
];

void main() {
  group('reset()', () {
    test('LudoGame.reset clears winner, tokens, and turn', () {
      final game = LudoGame(_players);
      // Force a mid/end-game state.
      game.winnerId = 'p0';
      game.currentPlayerIndex = 1;
      game.lastRoll = 6;
      for (final t in game.tokens['p0']!) {
        t.steps = 57; // home
      }

      game.reset();

      expect(game.winnerId, isNull);
      expect(game.currentPlayerIndex, 0);
      expect(game.lastRoll, 0);
      expect(game.tokensHome('p0'), 0);
      expect(game.tokens['p0']!.every((t) => t.steps == 0), isTrue);
    });

    test('SnakeLadderGame.reset sends everyone back to start', () {
      final game = SnakeLadderGame(_players);
      game.positions['p0'] = 100;
      game.positions['p1'] = 40;
      game.winnerId = 'p0';
      game.lastRoll = 5;
      game.turnManager.nextTurn();

      game.reset();

      expect(game.winnerId, isNull);
      expect(game.lastRoll, 0);
      expect(game.positions.values.every((v) => v == 0), isTrue);
      expect(game.turnManager.currentPlayer.id, 'p0');
    });
  });

  testWidgets('GameResultView shows winner, standings, and actions',
      (tester) async {
    var rematched = 0;
    var backed = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: GameResultView(
          winnerName: 'Alice',
          accent: Colors.red,
          standings: const [
            ResultStanding(
                rank: 1,
                name: 'Alice',
                color: Colors.red,
                detail: '4 / 4 home',
                isWinner: true),
            ResultStanding(
                rank: 2,
                name: 'Bob',
                color: Colors.green,
                detail: '1 / 4 home',
                isWinner: false),
          ],
          onRematch: () => rematched++,
          onBackToMenu: () => backed++,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Alice wins!'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Rematch'), findsOneWidget);
    expect(find.text('Back to menu'), findsOneWidget);

    await tester.tap(find.text('Rematch'));
    await tester.tap(find.text('Back to menu'));
    expect(rematched, 1);
    expect(backed, 1);
  });
}
