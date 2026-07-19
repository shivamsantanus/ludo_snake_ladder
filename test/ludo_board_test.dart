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

    // Tokens are unnumbered (a star, not a digit), so target the movable piece
    // by its stable board key: player 'a' is seat 0 → LudoColor.red, token 0.
    await tester.tap(find.byKey(const ValueKey('red-0')));
    expect(tapped, isNotNull);
    expect(tapped!.id, 0);
  });

  testWidgets('different colours on a safe cell fan out (each stays visible)',
      (tester) async {
    final game = LudoGame(players); // seat 0 = red, seat 1 = green

    // Land red-0 and green-0 on the SAME safe shared cell (index 8):
    //   red   start 0  → steps 9  → (0+9-1)%52 = 8
    //   green start 13 → steps 48 → (13+48-1)%52 = 8
    assert(safeCells.contains(8));
    game.tokens['a']![0].steps = 9;
    game.tokens['b']![0].steps = 48;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LudoBoard(game: game, onTokenTap: (_) {})),
    ));

    // Fanned → the two pieces sit at different positions so both are visible.
    final red = tester.getCenter(find.byKey(const ValueKey('red-0')));
    final green = tester.getCenter(find.byKey(const ValueKey('green-0')));
    expect(red, isNot(green));
  });

  testWidgets('same colour sharing a cell stays stacked (one spot)',
      (tester) async {
    final game = LudoGame(players);

    // Two RED tokens on the same safe cell (index 8): only one colour, so they
    // stack rather than fan.
    game.tokens['a']![0].steps = 9; // red → index 8
    game.tokens['a']![1].steps = 9; // red → index 8

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LudoBoard(game: game, onTokenTap: (_) {})),
    ));

    final a = tester.getCenter(find.byKey(const ValueKey('red-0')));
    final b = tester.getCenter(find.byKey(const ValueKey('red-1')));
    expect(a, b);
  });
}
