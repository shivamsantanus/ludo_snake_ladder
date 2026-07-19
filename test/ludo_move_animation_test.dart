import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';

/// Smallest seed whose first `roll()` equals [target] (1..6), so we can force a
/// specific roll deterministically (same trick as game_audio_events_test).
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

  // Verifies the two timing behaviours the animation depends on:
  //  1. the token stays put while the die finishes rolling (rollRevealDelay),
  //  2. it then advances exactly one cell per stepDelay — a hop at a time,
  //     not a jump straight to the destination.
  testWidgets('a Ludo move waits for the die, then hops one cell per stepDelay',
      (tester) async {
    final game = LudoGame(players, dice: Dice(seed: _seedForFirstRoll(3)));
    final token = game.tokens['a']![0];
    token.steps = 5; // already out on the shared path

    final reveal = game.rollRevealDelay;
    final step = game.stepDelay;

    // A binding to drive Future.delayed timers via tester.pump.
    await tester.pumpWidget(const SizedBox());

    game.rollDice(); // async; the timers below advance it
    await tester.pump();

    // Roll is known but nothing moves yet — the die is still settling.
    expect(game.isAnimating, isTrue);
    expect(token.steps, 5);

    // Still holding just before the reveal delay elapses.
    await tester.pump(reveal - const Duration(milliseconds: 50));
    expect(token.steps, 5, reason: 'token must wait for the die to settle');

    // Just past the reveal: the first hop lands.
    await tester.pump(const Duration(milliseconds: 100));
    expect(token.steps, 6, reason: 'first hop only after the reveal delay');

    // Then exactly one cell per stepDelay.
    await tester.pump(step);
    expect(token.steps, 7);
    await tester.pump(step);
    expect(token.steps, 8);

    // Let the move finish; the die frees up for the next turn.
    await tester.pump(const Duration(seconds: 2));
    expect(game.isAnimating, isFalse);
    expect(token.steps, 8); // 5 + a roll of 3, no overshoot
  });
}
