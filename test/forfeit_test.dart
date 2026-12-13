// F15: online, a player whose device is away too long is taken out of the
// match. These are the engine rules; the timing lives in match_sync_test.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_event.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/widgets/online_status_bar.dart';

const _a = Player(id: 'a', name: 'A', color: Colors.red);
const _b = Player(id: 'b', name: 'B', color: Colors.green);
const _c = Player(id: 'c', name: 'C', color: Colors.amber);

LudoGame _ludo(List<Player> players) => LudoGame(players)
  ..rollRevealDelay = Duration.zero
  ..stepDelay = Duration.zero
  ..enterDelay = Duration.zero
  ..homeLeapDelay = Duration.zero
  ..captureDelay = Duration.zero
  ..noMoveLinger = Duration.zero;

SnakeLadderGame _snl(List<Player> players) => SnakeLadderGame(players)
  ..diceSettle = Duration.zero
  ..stepDelay = Duration.zero
  ..ladderClimb = Duration.zero
  ..snakeSlide = Duration.zero
  ..noMoveLinger = Duration.zero;

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('Ludo forfeit', () {
    test('a seat that leaves loses its tokens and is skipped', () async {
      final g = _ludo([_a, _b, _c]);
      g.tokens['b']![0].steps = 12;
      g.tokens['b']![1].steps = totalStepsToFinish;
      g.homeOrder['b']!.add(1);

      g.forfeit('b');
      expect(g.hasLeft('b'), isTrue);
      expect(g.isOut('b'), isTrue);
      expect(g.tokens['b']!.every((t) => t.steps == 0), isTrue);
      expect(g.homeOrder['b'], isEmpty);
      expect(g.winnerId, isNull, reason: 'two players are still in');
      expect(g.currentPlayer.id, 'a', reason: "not b's turn: unchanged");

      // A's no-move roll passes the turn straight past B to C.
      await g.rollDice(forceRoll: 3);
      await _settle();
      expect(g.currentPlayer.id, 'c');
    });

    test('the player holding the turn passes it on', () {
      final g = _ludo([_a, _b, _c]);
      g.forfeit('a');
      expect(g.currentPlayer.id, 'b');
      expect(g.canRoll, isTrue);
      expect(g.message, contains('A left the match'));
    });

    test('a forfeit mid-choice clears the choice', () async {
      final g = _ludo([_a, _b, _c]);
      g.tokens['a']![0].steps = 5;
      await g.rollDice(forceRoll: 6); // yard token or the one out: a choice
      await _settle();
      expect(g.awaitingTokenChoice, isTrue);
      g.forfeit('a');
      expect(g.awaitingTokenChoice, isFalse);
      expect(g.currentPlayer.id, 'b');
      expect(g.lastRoll, 0);
    });

    test('2 players: the one left wins', () async {
      final g = _ludo([_a, _b]);
      final events = <GameEvent>[];
      g.events.listen(events.add);
      g.forfeit('a');
      await _settle();
      expect(g.winnerId, 'b');
      expect(events, [GameEvent.win]);
      expect(g.ranking.map((p) => p.id), ['b', 'a']);
    });

    test('the last one left after a finish: the finisher still wins', () {
      final g = _ludo([_a, _b, _c]);
      g.finishOrder.add('c'); // C took 1st, A and B played on
      g.forfeit('b');
      expect(g.winnerId, 'c');
      expect(g.ranking.map((p) => p.id), ['c', 'a', 'b']);
    });

    test('ranking puts leavers last, the last to leave first', () {
      final g = _ludo([
        _a,
        _b,
        _c,
        const Player(id: 'd', name: 'D', color: Colors.blue),
      ]);
      g.forfeit('a');
      g.forfeit('b');
      expect(g.winnerId, isNull);
      g.tokens['d']![0].steps = 4; // D ahead of C
      expect(g.ranking.map((p) => p.id), ['d', 'c', 'b', 'a']);
    });

    test('a finished seat or a second forfeit changes nothing', () {
      final g = _ludo([_a, _b, _c]);
      g.finishOrder.add('c');
      g.forfeit('c');
      expect(g.hasLeft('c'), isFalse);
      g.forfeit('b');
      g.forfeit('b');
      expect(g.forfeited, ['b']);
    });

    test('forfeits are saved and restored, and cleared by a rematch', () {
      final g = _ludo([_a, _b, _c]);
      g.forfeit('b');
      final back = LudoGame.fromJson([_a, _b, _c], g.toJson());
      expect(back.forfeited, ['b']);
      expect(back.isOut('b'), isTrue);
      back.reset();
      expect(back.forfeited, isEmpty);
    });
  });

  group('Snakes & Ladders forfeit', () {
    test('the turn skips a seat that left', () async {
      final g = _snl([_a, _b, _c]);
      g.forfeit('b');
      expect(g.hasLeft('b'), isTrue);
      await g.rollAndMove(forceRoll: 3); // no 1: stays home, turn passes
      expect(g.turnManager.currentPlayer.id, 'c');
      await g.rollAndMove(forceRoll: 3);
      expect(g.turnManager.currentPlayer.id, 'a');
    });

    test('the player holding the turn passes it on', () {
      final g = _snl([_a, _b, _c]);
      g.forfeit('a');
      expect(g.turnManager.currentPlayer.id, 'b');
    });

    test('one player left wins', () {
      final g = _snl([_a, _b, _c]);
      g.forfeit('a');
      expect(g.winnerId, isNull);
      g.forfeit('c');
      expect(g.winnerId, 'b');
      expect(g.canRoll, isFalse);
    });

    test('forfeits are saved and restored', () {
      final g = _snl([_a, _b, _c])..forfeit('c');
      final back = SnakeLadderGame.fromJson([_a, _b, _c], g.toJson());
      expect(back.forfeited, ['c']);
      back.reset();
      expect(back.forfeited, isEmpty);
    });
  });

  test('away countdown label', () {
    expect(awayLabel(const Duration(minutes: 2)), 'Away · 2:00');
    expect(awayLabel(const Duration(seconds: 104, milliseconds: 300)),
        'Away · 1:45');
    expect(awayLabel(const Duration(seconds: 9)), 'Away · 0:09');
    expect(awayLabel(Duration.zero), 'Away · 0:00');
  });
}
