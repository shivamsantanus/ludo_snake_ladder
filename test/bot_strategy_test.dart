import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_strategy.dart';

/// A red token's shared-loop cell (red's startIndex is 0), for readable setups.
int redCellAt(int steps) => (LudoColor.red.startIndex + steps - 1) % sharedPathLength;

/// Build an opponent token that sits on a given shared cell. Solved from the
/// colour's startIndex so tests can place a victim on an exact cell.
LudoToken opponentOnCell(LudoColor color, int cell, {int id = 0}) {
  for (var steps = 1; steps <= sharedPathLength - 1; steps++) {
    if ((color.startIndex + steps - 1) % sharedPathLength == cell) {
      return LudoToken(color: color, id: id, steps: steps);
    }
  }
  throw ArgumentError('$color never occupies cell $cell');
}

void main() {
  group('Player.isBot serialization', () {
    test('round-trips a bot seat', () {
      const p = Player(id: 'p1', name: 'Bot 2', color: Colors.green, isBot: true);
      final restored = Player.fromJson(p.toJson());
      expect(restored.isBot, isTrue);
      expect(restored.name, 'Bot 2');
    });

    test('defaults to human when the flag is absent (old saves)', () {
      final legacy = {
        'id': 'p0',
        'name': 'Player 1',
        'color': Colors.red.toARGB32(),
        // no 'isBot' key — pre-bot save
      };
      expect(Player.fromJson(legacy).isBot, isFalse);
    });

    test('a fresh human seat is not a bot', () {
      const p = Player(id: 'p0', name: 'Player 1', color: Colors.red);
      expect(p.isBot, isFalse);
      expect(Player.fromJson(p.toJson()).isBot, isFalse);
    });
  });

  group('chooseLudoToken priority ladder', () {
    test('1. capture beats releasing a token and crossing home', () {
      // roll 6: a yard token could be released, but a board token can capture.
      final yard = LudoToken(color: LudoColor.red, id: 0); // steps 0
      final capturer = LudoToken(color: LudoColor.red, id: 1, steps: 4);
      // roll 6 → steps 10 → lands on redCellAt(10); put a victim there.
      final victim = opponentOnCell(LudoColor.green, redCellAt(10));
      expect(safeCells.contains(redCellAt(10)), isFalse); // a real capture cell

      final choice = chooseLudoToken(
        movable: [yard, capturer],
        roll: 6,
        opponentTokens: [victim],
      );
      expect(choice, same(capturer));
    });

    test('capture prefers the most-advanced victim', () {
      // Two capturing moves; pick the one sending back the further-along piece.
      // capturesAdvanced lands on cell redCellAt(7); capturesWeak on redCellAt(12).
      final capturesAdvanced = LudoToken(color: LudoColor.red, id: 0, steps: 5); // roll 2 → cell of 7
      final capturesWeak = LudoToken(color: LudoColor.red, id: 1, steps: 10); // roll 2 → cell of 12
      final advancedVictim = opponentOnCell(LudoColor.green, redCellAt(7));
      final weakVictim = opponentOnCell(LudoColor.blue, redCellAt(12));
      // Sanity: the victim on the first cell really is further along.
      expect(advancedVictim.steps, greaterThan(weakVictim.steps));

      final choice = chooseLudoToken(
        movable: [capturesAdvanced, capturesWeak],
        roll: 2,
        opponentTokens: [advancedVictim, weakVictim],
      );
      expect(choice, same(capturesAdvanced),
          reason: 'captures the more-advanced victim');
    });

    test('landing on a safe cell is not a capture', () {
      // A move onto a NON-safe cell holding a modest victim IS a capture; a move
      // onto a SAFE cell holding a more-advanced opponent is NOT. If safe-cell
      // landings were wrongly counted, the safe move's bigger victim would win —
      // so choosing the real (non-safe) capture proves safe cells are excluded.
      final realCapturer = LudoToken(color: LudoColor.red, id: 0, steps: 4); // roll 6 → cell 9 (non-safe)
      final fakeCapturer = LudoToken(color: LudoColor.red, id: 1, steps: 3); // roll 6 → cell 8 (safe)
      expect(safeCells.contains(redCellAt(10)), isFalse);
      expect(safeCells.contains(redCellAt(9)), isTrue);

      final modestVictim = opponentOnCell(LudoColor.blue, redCellAt(10)); // on the real cell
      final advancedVictim = opponentOnCell(LudoColor.green, redCellAt(9)); // on the safe cell
      expect(advancedVictim.steps, greaterThan(modestVictim.steps));

      final choice = chooseLudoToken(
        movable: [fakeCapturer, realCapturer],
        roll: 6,
        opponentTokens: [modestVictim, advancedVictim],
      );
      expect(choice, same(realCapturer),
          reason: 'the safe-cell landing must not count as a capture');
    });

    test('2. releasing a yard token beats crossing home (no capture)', () {
      final yard = LudoToken(color: LudoColor.red, id: 0); // steps 0, released on a 6
      final almostHome = LudoToken(color: LudoColor.red, id: 1, steps: 50); // roll 6 → 56, into home stretch
      expect(50 + 6, greaterThanOrEqualTo(sharedPathLength)); // crosses home

      final choice = chooseLudoToken(
        movable: [yard, almostHome],
        roll: 6,
        opponentTokens: const [],
      );
      expect(choice, same(yard));
    });

    test('3. crossing home beats a plain advance', () {
      final crosser = LudoToken(color: LudoColor.red, id: 0, steps: 50); // roll 3 → 53, home stretch
      final plodder = LudoToken(color: LudoColor.red, id: 1, steps: 4); // roll 3 → 7, plain advance
      expect(50 + 3, greaterThanOrEqualTo(sharedPathLength));

      final choice = chooseLudoToken(
        movable: [crosser, plodder],
        roll: 3,
        opponentTokens: const [],
      );
      expect(choice, same(crosser));
    });

    test('crossing prefers the token landing closest to home', () {
      final a = LudoToken(color: LudoColor.red, id: 0, steps: 50); // roll 3 → 53
      final b = LudoToken(color: LudoColor.red, id: 1, steps: 53); // roll 3 → 56 (closer to 57 home)
      final choice = chooseLudoToken(
        movable: [a, b],
        roll: 3,
        opponentTokens: const [],
      );
      expect(choice, same(b));
    });

    test('3. landing on a safe star cell beats a plain advance', () {
      final ontoSafe = LudoToken(color: LudoColor.red, id: 0, steps: 3); // roll 6 → 9 → cell 8 (safe)
      final furtherAdvance = LudoToken(color: LudoColor.red, id: 1, steps: 20); // roll 6 → 26 → cell 25
      expect(safeCells.contains(redCellAt(9)), isTrue);
      expect(safeCells.contains(redCellAt(26)), isFalse);

      final choice = chooseLudoToken(
        movable: [furtherAdvance, ontoSafe],
        roll: 6,
        opponentTokens: const [],
      );
      expect(choice, same(ontoSafe),
          reason: 'parking on a safe star outranks a plain (further) advance');
    });

    test('home progress outranks a safe-cell landing (same tier, by distance)',
        () {
      final home = LudoToken(color: LudoColor.red, id: 0, steps: 50); // roll 3 → 53 (home stretch)
      final ontoSafe = LudoToken(color: LudoColor.red, id: 1, steps: 6); // roll 3 → 9 → cell 8 (safe)
      expect(safeCells.contains(redCellAt(9)), isTrue);

      final choice = chooseLudoToken(
        movable: [ontoSafe, home],
        roll: 3,
        opponentTokens: const [],
      );
      expect(choice, same(home),
          reason: 'finishing / home beats parking on a star');
    });

    test('4a. advance prefers an exposed token over a sheltered one', () {
      final exposed = LudoToken(color: LudoColor.red, id: 0, steps: 4); // cell 3 (non-safe)
      final sheltered = LudoToken(color: LudoColor.red, id: 1, steps: 9); // cell 8 (safe)
      expect(safeCells.contains(redCellAt(4)), isFalse);
      expect(safeCells.contains(redCellAt(9)), isTrue);

      final choice = chooseLudoToken(
        movable: [sheltered, exposed],
        roll: 1,
        opponentTokens: const [],
      );
      expect(choice, same(exposed),
          reason: 'move the one already at risk, keep the sheltered one safe');
    });

    test('4b. among exposed tokens, advance the furthest along', () {
      final near = LudoToken(color: LudoColor.red, id: 0, steps: 4); // cell 3
      final far = LudoToken(color: LudoColor.red, id: 1, steps: 20); // cell 19 (non-safe)
      expect(safeCells.contains(redCellAt(20)), isFalse);

      final choice = chooseLudoToken(
        movable: [near, far],
        roll: 1,
        opponentTokens: const [],
      );
      expect(choice, same(far));
    });
  });
}
