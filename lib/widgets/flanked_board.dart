import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/ludo/ludo_player_card.dart';

/// Whether a game screen plays in its landscape layout (F6): a screen at
/// least 1.2× as wide as it is tall. A near-square screen (an unfolded
/// foldable) keeps the portrait column, which gives it the bigger board.
bool useFlankedLayout(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= size.height * 1.2;
}

/// The landscape play area (F6, user's pick A2): the board in the middle at
/// full height, two player cards stacked on each side, each against the board
/// beside its own yard (top card level with the board's top edge, bottom card
/// with its bottom edge). The header strip above holds the ad.
///
/// The cards are the compact [LudoPlayerCard] ([LudoPlayerCard.minHeight]
/// tall, [cardWidth] wide) drawn at [cardScale]: 58 × 187 on screen. The user
/// found the full-size cards too big beside the board.
class FlankedBoard extends StatelessWidget {
  /// The card's laid-out width, before [cardScale].
  static const double cardWidth = 220;

  /// How big the cards are drawn (the user's pick A2: 85%).
  static const double cardScale = 0.85;

  /// The height to build a card at.
  static const double cardHeight = LudoPlayerCard.minHeight;

  static const double _gap = 14;

  final Widget board;

  /// The card for the seat in [corner] of the board, built [cardHeight] tall
  /// (an empty seat may give an empty box).
  final Widget Function(Alignment corner) cardAt;

  const FlankedBoard({super.key, required this.board, required this.cardAt});

  @override
  Widget build(BuildContext context) {
    const shownW = cardWidth * cardScale;
    const shownH = cardHeight * cardScale;
    Widget slot(Alignment corner) => Align(
          // Against the board: left-column cards hug their right edge.
          alignment:
              corner.x < 0 ? Alignment.centerRight : Alignment.centerLeft,
          child: SizedBox(
            width: shownW,
            height: shownH,
            child: FittedBox(
              child: SizedBox(
                width: cardWidth,
                height: cardHeight,
                child: cardAt(corner),
              ),
            ),
          ),
        );
    Widget column(Alignment top, Alignment bottom) => Expanded(
          child: Column(children: [
            slot(top),
            const Spacer(),
            slot(bottom),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: LayoutBuilder(builder: (context, box) {
        // As tall as the room allows, but never so wide that a side column
        // can't hold its cards (a tablet on its side).
        final side = math.max(
            0.0,
            math.min(
                box.maxHeight, box.maxWidth - 2 * (shownW + _gap)));
        return Center(
          child: SizedBox(
            height: side,
            child: Row(children: [
              column(Alignment.topLeft, Alignment.bottomLeft),
              const SizedBox(width: _gap),
              SizedBox.square(dimension: side, child: board),
              const SizedBox(width: _gap),
              column(Alignment.topRight, Alignment.bottomRight),
            ]),
          ),
        );
      }),
    );
  }
}
