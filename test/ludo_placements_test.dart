// F16: a player who finishes takes a place and drops out of the turn order;
// the rest play on until one is left.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_event.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';

const _three = [
  Player(id: 'a', name: 'A', color: Colors.red),
  Player(id: 'b', name: 'B', color: Colors.green),
  Player(id: 'c', name: 'C', color: Colors.amber),
];

LudoGame _fast(List<Player> players) => LudoGame(players)
  ..rollRevealDelay = Duration.zero
  ..stepDelay = Duration.zero
  ..enterDelay = Duration.zero
  ..homeLeapDelay = Duration.zero
  ..captureDelay = Duration.zero
  ..noMoveLinger = Duration.zero;

/// [id]'s tokens 0–2 home, token 3 one step short.
void _oneShort(LudoGame g, String id) {
  final t = g.tokens[id]!;
  for (var i = 0; i < 3; i++) {
    t[i].steps = totalStepsToFinish;
  }
  t[3].steps = totalStepsToFinish - 1;
}

Future<void> _roll(WidgetTester tester, LudoGame g, int face) async {
  g.rollDice(forceRoll: face);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('3 players: the first to finish takes 1st and the rest play on',
      (tester) async {
    final g = _fast(_three);
    final events = <GameEvent>[];
    final sub = g.events.listen(events.add);
    _oneShort(g, 'a');

    await _roll(tester, g, 1);
    expect(g.finishOrder, ['a']);
    expect(g.placeOf('a'), 1);
    expect(g.isOut('a'), isTrue);
    expect(g.winnerId, isNull, reason: 'two players are still playing');
    expect(g.currentPlayer.id, 'b',
        reason: 'the finisher\'s extra roll (token home) is dropped');
    expect(g.message, contains('finished 1st'));
    await tester.pump();
    expect(events.where((e) => e.turningPoint), [GameEvent.placed]);

    // b and c have nothing out: no-move rolls pass the turn, skipping a.
    await _roll(tester, g, 3);
    expect(g.currentPlayer.id, 'c');
    await _roll(tester, g, 3);
    expect(g.currentPlayer.id, 'b', reason: 'a is out of the turn order');

    // b finishes: only c is left, so the match is over.
    await _roll(tester, g, 3);
    expect(g.currentPlayer.id, 'c');
    await _roll(tester, g, 3);
    _oneShort(g, 'b');
    await _roll(tester, g, 1);
    expect(g.finishOrder, ['a', 'b']);
    expect(g.winnerId, 'a', reason: '1st place wins');
    expect(g.message, 'A wins!');
    expect(g.ranking.map((p) => p.id), ['a', 'b', 'c']);
    await tester.pump();
    expect(events.where((e) => e.turningPoint), [GameEvent.placed, GameEvent.win]);
    unawaited(sub.cancel());
  });

  testWidgets('2 players: the first finish still ends the match',
      (tester) async {
    final g = _fast(_three.take(2).toList());
    _oneShort(g, 'a');
    await _roll(tester, g, 1);
    expect(g.winnerId, 'a');
    expect(g.finishOrder, ['a']);
    expect(g.canRoll, isFalse);
  });

  testWidgets('home slots follow the order tokens got home', (tester) async {
    final g = _fast(_three);
    final t = g.tokens['a']!;
    t[2].steps = totalStepsToFinish - 1;
    await _roll(tester, g, 1); // token 2 home first (one legal move)
    expect(g.homeOrder['a'], [2]);
    expect(g.homeSlot(t[2]), 0);
    expect(g.homeSlot(t[0]), isNull, reason: 'not home');
  });

  test('ranking: finishers first, then tokens home, then steps, then seat',
      () {
    final g = LudoGame([
      ..._three,
      const Player(id: 'd', name: 'D', color: Colors.blue),
    ]);
    g.finishOrder.add('c');
    g.tokens['a']![0].steps = 10;
    g.tokens['b']![0].steps = totalStepsToFinish;
    g.tokens['d']![0].steps = 30;
    expect(g.ranking.map((p) => p.id), ['c', 'b', 'd', 'a']);
    // Equal homes and steps: seat order.
    g.tokens['d']![0].steps = 10;
    expect(g.ranking.map((p) => p.id), ['c', 'b', 'a', 'd']);
  });

  test('save and restore keep places and home order', () {
    final g = LudoGame(_three);
    for (final t in g.tokens['a']!) {
      t.steps = totalStepsToFinish;
    }
    g.finishOrder.add('a');
    g.homeOrder['a']!.addAll([3, 1, 0, 2]);
    g.tokens['b']![1].steps = totalStepsToFinish;
    g.homeOrder['b']!.add(1);
    g.currentPlayerIndex = 1;

    final back = LudoGame.fromJson(_three, g.toJson());
    expect(back.finishOrder, ['a']);
    expect(back.isOut('a'), isTrue);
    expect(back.homeOrder['a'], [3, 1, 0, 2]);
    expect(back.homeSlot(back.tokens['a']![3]), 0);
    expect(back.homeSlot(back.tokens['b']![1]), 0);
    expect(back.toJson(), g.toJson());
  });

  test('an old save (no F16 fields) still restores', () {
    final g = LudoGame(_three);
    final json = g.toJson()
      ..remove('finishOrder')
      ..remove('homeOrder');
    json['winnerId'] = 'b';
    (json['tokens'] as Map)['a'] = [57, 57, 0, 0];
    final back = LudoGame.fromJson(_three, json);
    expect(back.finishOrder, ['b'], reason: 'an old finished save: winner 1st');
    expect(back.homeOrder['a'], isEmpty);
    // Home tokens with no known order fall back to id order.
    expect(back.homeSlot(back.tokens['a']![0]), 0);
    expect(back.homeSlot(back.tokens['a']![1]), 1);
  });

  test('reset clears places and home order', () {
    final g = LudoGame(_three);
    g.finishOrder.add('a');
    g.homeOrder['a']!.add(0);
    g.reset();
    expect(g.finishOrder, isEmpty);
    expect(g.homeOrder['a'], isEmpty);
  });
}
