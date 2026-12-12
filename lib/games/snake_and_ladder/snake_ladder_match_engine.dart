import 'package:flutter/foundation.dart';

import '../../core/online/match_sync.dart';
import 'snake_ladder_game.dart';

/// Plugs a [SnakeLadderGame] into `MatchSync` for online play. There is no
/// token choice in Snakes & Ladders, so only rolls ever cross the network.
class SnakeLadderMatchEngine implements MatchEngine {
  final SnakeLadderGame game;

  SnakeLadderMatchEngine(this.game);

  @override
  Listenable get listenable => game;

  @override
  String get currentPlayerId => game.turnManager.currentPlayer.id;

  @override
  String get currentPlayerName => game.turnManager.currentPlayer.name;

  @override
  bool get currentIsBot => game.turnManager.currentPlayer.isBot;

  /// The pacing to restore when fast-forward ends; null while not fast.
  List<Duration>? _paced;

  @override
  set fastForward(bool on) {
    if (on && _paced == null) {
      _paced = [
        game.diceSettle,
        game.stepDelay,
        game.slidePerCell,
        game.noMoveLinger,
      ];
      game
        ..diceSettle = Duration.zero
        ..stepDelay = Duration.zero
        ..slidePerCell = Duration.zero // zero → jumps are instant
        ..noMoveLinger = Duration.zero;
    } else if (!on && _paced != null) {
      final p = _paced!;
      game
        ..diceSettle = p[0]
        ..stepDelay = p[1]
        ..slidePerCell = p[2]
        ..noMoveLinger = p[3];
      _paced = null;
    }
  }

  @override
  bool get isFinished => game.winnerId != null;

  @override
  bool get canRoll => game.canRoll;

  @override
  bool get awaitingChoice => false;

  @override
  bool isLegalChoice(int tokenId) => false;

  @override
  int autoPickTokenId() =>
      throw StateError('Snakes & Ladders has no token choice');

  @override
  void applyRoll(int face) => game.rollAndMove(forceRoll: face);

  @override
  void applySelect(int tokenId) {}

  @override
  bool isOut(String playerId) => game.hasLeft(playerId);

  @override
  bool hasLeft(String playerId) => game.hasLeft(playerId);

  @override
  void applyForfeit(String playerId) => game.forfeit(playerId);
}
