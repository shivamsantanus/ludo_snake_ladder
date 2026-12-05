import 'package:flutter/material.dart';

enum LudoColor { red, green, yellow, blue }

extension LudoColorX on LudoColor {
  /// The vivid board palette (F12 redesign): yards, lanes, tokens, the die
  /// and the player cards all draw from these.
  Color get color {
    switch (this) {
      case LudoColor.red:
        return const Color(0xFFE53935);
      case LudoColor.green:
        return const Color(0xFF43A047);
      case LudoColor.yellow:
        return const Color(0xFFFBC02D);
      case LudoColor.blue:
        return const Color(0xFF1E88E5);
    }
  }

  String get label {
    switch (this) {
      case LudoColor.red:
        return 'Red';
      case LudoColor.green:
        return 'Green';
      case LudoColor.yellow:
        return 'Yellow';
      case LudoColor.blue:
        return 'Blue';
    }
  }

  /// Index into the 52-cell shared path where this color's tokens enter.
  int get startIndex {
    switch (this) {
      case LudoColor.red:
        return 0;
      case LudoColor.green:
        return 13;
      case LudoColor.yellow:
        return 26;
      case LudoColor.blue:
        return 39;
    }
  }
}

/// Cells that make up the loop shared by every color.
const int sharedPathLength = 52;

/// Cells in a color's private run-in, including the final home cell.
const int homeStretchLength = 6;

/// Total steps a token must accumulate (from entering the board) to finish:
/// 51 steps around the shared loop + 6 steps up the home stretch.
const int totalStepsToFinish = sharedPathLength - 1 + homeStretchLength;

/// Shared-path cells where a token can't be captured.
const List<int> safeCells = [0, 8, 13, 21, 26, 34, 39, 47];

class LudoToken {
  final LudoColor color;
  final int id;

  /// 0 = waiting in the yard. 1..51 = on the shared path.
  /// 52..57 = in the home stretch, with 57 meaning "home".
  int steps;

  LudoToken({required this.color, required this.id, this.steps = 0});

  bool get isInYard => steps == 0;

  bool get isHome => steps == totalStepsToFinish;

  int? get sharedIndex {
    if (steps < 1 || steps > sharedPathLength - 1) return null;
    return (color.startIndex + steps - 1) % sharedPathLength;
  }

  int? get homeStretchIndex {
    if (steps < sharedPathLength) return null;
    return steps - sharedPathLength;
  }
}
