import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';

const _players = [
  Player(id: 'p0', name: 'Alice', color: Colors.red),
  Player(id: 'p1', name: 'Bob', color: Colors.green),
];

void main() {
  test('LudoGame serializes and restores its resumable state', () {
    final game = LudoGame(_players);
    game.currentPlayerIndex = 1;
    game.lastRoll = 6;
    game.message = 'custom message';
    game.tokens['p0']![0].steps = 5;
    game.tokens['p0']![2].steps = 30;
    game.tokens['p1']![3].steps = 57; // reached home

    final restored = LudoGame.fromJson(_players, game.toJson());

    expect(restored.currentPlayerIndex, 1);
    expect(restored.lastRoll, 6);
    expect(restored.message, 'custom message');
    expect(restored.tokens['p0']![0].steps, 5);
    expect(restored.tokens['p0']![2].steps, 30);
    expect(restored.tokens['p1']![3].steps, 57);
    expect(restored.tokensHome('p1'), 1);
    expect(restored.winnerId, isNull);
  });

  test('SnakeLadderGame restores positions, turn, and the SAME board', () {
    final game = SnakeLadderGame(_players, layout: BoardLayout.classic());
    game.positions['p0'] = 38;
    game.positions['p1'] = 12;
    game.lastRoll = 4;
    game.turnManager.nextTurn(); // now player index 1

    final restored = SnakeLadderGame.fromJson(_players, game.toJson());

    expect(restored.positions['p0'], 38);
    expect(restored.positions['p1'], 12);
    expect(restored.lastRoll, 4);
    expect(restored.turnManager.currentIndex, 1);
    // The exact board (snakes + ladders) must come back, not a new random one.
    expect(restored.snakes, BoardLayout.classic().snakes);
    expect(restored.ladders, BoardLayout.classic().ladders);
  });

  test('a restored S&L game still gets a fresh board on rematch', () {
    final game = SnakeLadderGame(_players, layout: BoardLayout.classic());
    final restored = SnakeLadderGame.fromJson(_players, game.toJson());
    // fromJson must NOT pin the layout as fixed — reset() should re-randomise.
    restored.reset();
    final classic = BoardLayout.classic().snakes;
    // Overwhelmingly likely to differ from the classic board.
    expect(restored.snakes, isNot(equals(classic)));
  });

  group('GameStorage', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('starts empty, then saves / loads / clears one slot', () async {
      final storage = GameStorage();
      expect(await storage.load(), isNull);

      final game = SnakeLadderGame(_players, layout: BoardLayout.classic());
      game.positions['p0'] = 50;
      await storage.save(game.toEnvelope());

      final loaded = await storage.load();
      expect(loaded, isNotNull);
      expect(loaded!.gameType, GameStorage.snakeLadder);
      expect(loaded.players.length, 2);
      expect(loaded.players[0].id, 'p0');
      // Player colour survives the round-trip.
      expect(loaded.players[0].color.toARGB32(), Colors.red.toARGB32());

      final restored = SnakeLadderGame.fromJson(loaded.players, loaded.game);
      expect(restored.positions['p0'], 50);

      await storage.clear();
      expect(await storage.load(), isNull);
    });

    test('a later save overwrites the single slot', () async {
      final storage = GameStorage();
      await storage.save(LudoGame(_players).toEnvelope());
      await storage.save(
          SnakeLadderGame(_players, layout: BoardLayout.classic()).toEnvelope());

      final loaded = await storage.load();
      expect(loaded!.gameType, GameStorage.snakeLadder);
    });
  });
}
