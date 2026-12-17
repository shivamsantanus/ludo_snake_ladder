import 'package:flutter/material.dart';

import 'ladder_styles.dart';
import 'move_effects.dart';
import 'snake_styles.dart';

/// A matching snake and ladder design for the Snakes & Ladders board.
@immutable
class SnakeLadderPair {
  final SnakeStyle snake;
  final LadderStyle ladder;
  const SnakeLadderPair(this.snake, this.ladder);
}

/// The parts of a theme's boards that aren't colours (F21, F22), carried on
/// the app theme next to the board skin (read with `context.boardLook`): the
/// Snakes & Ladders pieces and both games' small move effects.
@immutable
class BoardLook extends ThemeExtension<BoardLook> {
  /// The theme's snake and ladder designs. A board uses one pair throughout,
  /// see [pairFor].
  final List<SnakeLadderPair> pairs;
  final MoveEffects effects;

  const BoardLook({required this.pairs, required this.effects});

  static const BoardLook classic = BoardLook(pairs: [
    SnakeLadderPair(SnakeStyle.storybook, LadderStyle.timber),
    SnakeLadderPair(SnakeStyle.diamondback, LadderStyle.painted),
    SnakeLadderPair(SnakeStyle.coralBands, LadderStyle.brass),
  ], effects: MoveEffects.stars);

  static const BoardLook wood = BoardLook(pairs: [
    SnakeLadderPair(SnakeStyle.carved, LadderStyle.planks),
    SnakeLadderPair(SnakeStyle.toyBlocks, LadderStyle.dowels),
    SnakeLadderPair(SnakeStyle.vine, LadderStyle.branches),
  ], effects: MoveEffects.chips);

  static const BoardLook neon = BoardLook(pairs: [
    SnakeLadderPair(SnakeStyle.glassTube, LadderStyle.neonTubes),
    SnakeLadderPair(SnakeStyle.ledChain, LadderStyle.ledStrips),
    SnakeLadderPair(SnakeStyle.plasma, LadderStyle.liftBeam),
  ], effects: MoveEffects.spark);

  static const BoardLook candy = BoardLook(pairs: [
    SnakeLadderPair(SnakeStyle.striped, LadderStyle.candyCane),
    SnakeLadderPair(SnakeStyle.gummy, LadderStyle.wafer),
    SnakeLadderPair(SnakeStyle.gumballs, LadderStyle.liquorice),
  ], effects: MoveEffects.sprinkles);

  static const BoardLook ocean = BoardLook(pairs: [
    SnakeLadderPair(SnakeStyle.reefEel, LadderStyle.shipRope),
    SnakeLadderPair(SnakeStyle.seaSerpent, LadderStyle.coral),
    SnakeLadderPair(SnakeStyle.tentacle, LadderStyle.pearls),
  ], effects: MoveEffects.splash);

  /// The pair a board with these [snakes] and [ladders] wears. It comes from
  /// the layout itself, so each new board is as good as a random pick, while a
  /// resumed match and the other phones in an online one get the same.
  SnakeLadderPair pairFor(Map<int, int> snakes, Map<int, int> ladders) {
    var sum = 0;
    for (final e in snakes.entries) {
      sum += e.key * 3 + e.value;
    }
    for (final e in ladders.entries) {
      sum += e.key + e.value * 5;
    }
    return pairs[sum % pairs.length];
  }

  @override
  BoardLook copyWith() => this;

  /// Swaps the whole look at the halfway point; there's nothing to blend.
  @override
  BoardLook lerp(BoardLook? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension BoardLookContext on BuildContext {
  /// The equipped look; the Classic one when the theme has none (bare test
  /// apps).
  BoardLook get boardLook =>
      Theme.of(this).extension<BoardLook>() ?? BoardLook.classic;
}
