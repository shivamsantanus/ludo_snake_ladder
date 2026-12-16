// How strong is each bot level? Plays whole 2-player Ludo matches between
// two levels on the real engine (every delay at zero) and prints who won.
//
//   flutter test tool/sim/bot_levels_test.dart
//
// Lives outside test/, so the normal suite skips it. Use it after changing
// `chooseLudoToken`: hard should beat normal, and normal should beat easy.
// ignore_for_file: avoid_print
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';

const _games = 400;

/// Plays one match; returns the winner's index (0 or 1).
Future<int> _play(BotLevel a, BotLevel b, int seed) async {
  final players = [
    Player(id: 'a', name: 'A', color: Colors.red, isBot: true, botLevel: a),
    Player(id: 'b', name: 'B', color: Colors.green, isBot: true, botLevel: b),
  ];
  final game = LudoGame(players, dice: Dice(seed: seed))
    ..botRandom = math.Random(seed)
    ..rollRevealDelay = Duration.zero
    ..stepDelay = Duration.zero
    ..enterDelay = Duration.zero
    ..homeLeapDelay = Duration.zero
    ..captureDelay = Duration.zero
    ..noMoveLinger = Duration.zero
    ..botMoveDelay = Duration.zero;
  // The second seat starts every other match, so going first evens out.
  game.currentPlayerIndex = seed.isOdd ? 1 : 0;
  while (game.winnerId == null) {
    if (game.canRoll) {
      await game.rollDice();
    } else {
      await Future<void>.delayed(Duration.zero);
    }
  }
  final winner = game.winnerId == 'a' ? 0 : 1;
  game.dispose();
  return winner;
}

Future<double> _share(BotLevel a, BotLevel b) async {
  var wins = 0;
  for (var seed = 0; seed < _games; seed++) {
    if (await _play(a, b, seed) == 0) wins++;
  }
  final share = wins / _games;
  print('${a.label} beat ${b.label} in $wins of $_games '
      '(${(share * 100).toStringAsFixed(1)}%)');
  return share;
}

void main() {
  test('bot levels differ in strength', () async {
    final hard = await _share(BotLevel.hard, BotLevel.normal);
    final normal = await _share(BotLevel.normal, BotLevel.easy);
    final top = await _share(BotLevel.hard, BotLevel.easy);
    expect(hard, greaterThan(0.5));
    expect(normal, greaterThan(0.5));
    expect(top, greaterThan(normal));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
