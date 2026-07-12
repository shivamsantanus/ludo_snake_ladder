import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';

void main() {
  const players = [
    Player(id: 'a', name: 'A', color: Colors.red),
    Player(id: 'b', name: 'B', color: Colors.green),
  ];

  testWidgets('LudoBoard renders with tokens across every state', (tester) async {
    final game = LudoGame(players);

    // Force one token per state: yard, shared path, home stretch, home.
    final tokens = game.tokens['a']!;
    tokens[0].steps = 0; // yard
    tokens[1].steps = 5; // shared path
    tokens[2].steps = sharedPathLength + 2; // home stretch
    tokens[3].steps = totalStepsToFinish; // home

    LudoToken? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LudoBoard(game: game, onTokenTap: (t) => tapped = t),
      ),
    ));

    expect(tester.takeException(), isNull);
    // 2 players x 4 tokens = 8 pieces on the board.
    expect(find.byType(GestureDetector), findsNWidgets(8));
    expect(tapped, isNull);
  });

  testWidgets('tapping a movable token invokes the callback', (tester) async {
    final game = LudoGame(players)
      ..lastRoll = 6
      ..movableTokens = [];
    // Make token 0 movable by hand (roll of 6 lets a yard token out).
    game.movableTokens = [game.tokens['a']![0]];

    LudoToken? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LudoBoard(game: game, onTokenTap: (t) => tapped = t),
      ),
    ));

    await tester.tap(find.text('1').first);
    expect(tapped, isNotNull);
    expect(tapped!.id, 0);
  });
}
