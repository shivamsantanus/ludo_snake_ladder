import 'dart:math';

/// A standard six-sided die, shared by every board game module.
///
/// Pass a [seed] for a deterministic sequence (used by tests to force a
/// specific roll); omit it for real randomness.
class Dice {
  final Random _random;

  Dice({int? seed}) : _random = Random(seed);

  int roll() => _random.nextInt(6) + 1;

  /// A replayed roll must be a real die face — anything else means a corrupt
  /// or tampered network message.
  static bool isValidFace(int value) => value >= 1 && value <= 6;
}
