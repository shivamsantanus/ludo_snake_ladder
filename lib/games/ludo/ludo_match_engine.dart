import 'package:flutter/foundation.dart';

import '../../core/online/match_sync.dart';
import 'ludo_game.dart';

/// Plugs a [LudoGame] into `MatchSync` for online play.
///
/// Turns off the engine's own auto-pick timer: in an online match every device
/// runs a copy of this engine, and `MatchSync` lets only the turn's owner make
/// that pick.
class LudoMatchEngine implements MatchEngine {
  final LudoGame game;

  LudoMatchEngine(this.game) {
    game.autoMoveEnabled = false;
  }

  @override
  Listenable get listenable => game;

  @override
  String get currentPlayerId => game.currentPlayer.id;

  @override
  bool get currentIsBot => game.currentPlayer.isBot;

  @override
  bool get isFinished => game.winnerId != null;

  @override
  bool get canRoll => game.canRoll;

  @override
  bool get awaitingChoice => game.awaitingTokenChoice;

  @override
  bool isLegalChoice(int tokenId) => game.movableTokenById(tokenId) != null;

  @override
  int autoPickTokenId() => game.autoPickToken().id;

  @override
  void applyRoll(int face) => game.rollDice(forceRoll: face);

  @override
  void applySelect(int tokenId) {
    final token = game.movableTokenById(tokenId);
    if (token != null) game.selectToken(token);
  }
}
