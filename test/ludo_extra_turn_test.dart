import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';

/// Smallest seed whose first `roll()` equals [target] (1..6), to force a roll
/// deterministically (same trick as ludo_move_animation_test).
int _seedForFirstRoll(int target) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == target) return s;
  }
  throw StateError('no seed produced a first roll of $target');
}

void main() {
  const players = [
    Player(id: 'a', name: 'A', color: Colors.red),
    Player(id: 'b', name: 'B', color: Colors.green),
  ];

  LudoGame fastGame(int roll) {
    final game = LudoGame(players, dice: Dice(seed: _seedForFirstRoll(roll)));
    game.rollRevealDelay = Duration.zero;
    game.stepDelay = Duration.zero;
    return game;
  }

  testWidgets('getting a token home (not a win) grants an extra roll',
      (tester) async {
    final game = fastGame(3);
    // A's token 0 is three steps from home (57); its other three tokens stay in
    // the yard so a roll of 3 has exactly ONE legal move (yard needs a 6).
    game.tokens['a']![0].steps = 54;

    await tester.pumpWidget(const SizedBox());
    game.rollDice();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // let the hops resolve

    expect(game.tokens['a']![0].isHome, isTrue);
    expect(game.winnerId, isNull, reason: 'three tokens still out — not a win');
    expect(game.currentPlayerIndex, 0,
        reason: 'reaching home keeps the turn (roll again)');
    expect(game.message, contains('got a token home'));
  });

  testWidgets('a plain move (no home, no 6, no capture) passes the turn',
      (tester) async {
    final game = fastGame(3);
    game.tokens['a']![0].steps = 5; // mid-board; a 3 lands on 8, nothing special

    await tester.pumpWidget(const SizedBox());
    game.rollDice();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(game.tokens['a']![0].steps, 8);
    expect(game.currentPlayerIndex, 1, reason: 'a plain move ends the turn');
  });
}
