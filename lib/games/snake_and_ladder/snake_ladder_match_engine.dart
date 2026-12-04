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
  bool get currentIsBot => game.turnManager.currentPlayer.isBot;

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
}
