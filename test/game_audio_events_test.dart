import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_event.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';

/// Smallest seed whose first `roll()` equals [target] (1..6). Lets us force a
/// specific roll deterministically without exposing the RNG.
int _seedForFirstRoll(int target) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == target) return s;
  }
  throw StateError('no seed produced a first roll of $target');
}

void main() {
  final players = [
    const Player(id: 'p1', name: 'A', color: Colors.red),
    const Player(id: 'p2', name: 'B', color: Colors.blue),
  ];

  test('landing on a ladder foot emits ladderClimb', () async {
    // Ladder at foot 1 -> 38. From 0, a roll of 1 lands on it.
    final game =
        SnakeLadderGame(players, layout: BoardLayout.classic(), dice: Dice(seed: _seedForFirstRoll(1)))
          ..diceSettle = Duration.zero
          ..stepDelay = Duration.zero
          ..ladderClimb = Duration.zero
          ..snakeSlide = Duration.zero;
    final events = <GameEvent>[];
    game.events.listen(events.add);

    await game.rollAndMove();
    await Future<void>.delayed(Duration.zero); // let the broadcast flush

    expect(game.ladders[1], 38);
    expect(game.positions['p1'], 38);
    expect(events, contains(GameEvent.ladderClimb));
  });

  test('landing on a snake head emits snakeBite', () async {
    // Snake head at 16 -> 6. Start p1 at 10; a roll of 6 lands on 16.
    final game =
        SnakeLadderGame(players, layout: BoardLayout.classic(), dice: Dice(seed: _seedForFirstRoll(6)))
          ..diceSettle = Duration.zero
          ..stepDelay = Duration.zero
          ..ladderClimb = Duration.zero
          ..snakeSlide = Duration.zero;
    game.positions['p1'] = 10;
    final events = <GameEvent>[];
    game.events.listen(events.add);

    await game.rollAndMove();
    await Future<void>.delayed(Duration.zero);

    expect(game.snakes[16], 6);
    expect(game.positions['p1'], 6);
    expect(events, contains(GameEvent.snakeBite));
  });

  test('a plain move on the board emits no turning-point event', () async {
    // Already on the board at 5; a roll of 2 walks to 7 — no snake, no ladder.
    final game =
        SnakeLadderGame(players, layout: BoardLayout.classic(), dice: Dice(seed: _seedForFirstRoll(2)))
          ..diceSettle = Duration.zero
          ..stepDelay = Duration.zero
          ..ladderClimb = Duration.zero
          ..snakeSlide = Duration.zero;
    game.positions['p1'] = 5;
    final events = <GameEvent>[];
    game.events.listen(events.add);

    await game.rollAndMove();
    await Future<void>.delayed(Duration.zero);

    expect(game.positions['p1'], 7);
    expect(events.where((e) => e.turningPoint), isEmpty);
    // The routine beats (F3): the roll, then one hop per square.
    expect(events, [GameEvent.diceRoll, GameEvent.step, GameEvent.step]);
  });

  test('must roll a 1 to leave the start house', () async {
    // From the start house, a roll of 2 does not enter the board; turn passes.
    final game =
        SnakeLadderGame(players, layout: BoardLayout.classic(), dice: Dice(seed: _seedForFirstRoll(2)))
          ..diceSettle = Duration.zero
          ..stepDelay = Duration.zero
          ..ladderClimb = Duration.zero
          ..snakeSlide = Duration.zero
          ..noMoveLinger = Duration.zero;

    await game.rollAndMove();

    expect(game.positions['p1'], 0); // still in the house
    expect(game.turnManager.currentPlayer.id, 'p2'); // turn advanced
  });

  test('rolling a 1 enters the board and grants an extra turn', () async {
    final game =
        SnakeLadderGame(players, layout: BoardLayout.classic(), dice: Dice(seed: _seedForFirstRoll(1)))
          ..diceSettle = Duration.zero
          ..stepDelay = Duration.zero
          ..ladderClimb = Duration.zero
          ..snakeSlide = Duration.zero;

    await game.rollAndMove();

    // Entered on square 1, which has a ladder to 38.
    expect(game.positions['p1'], 38);
    // A 1 is an extra turn, so it's still p1's turn.
    expect(game.turnManager.currentPlayer.id, 'p1');
  });
}
