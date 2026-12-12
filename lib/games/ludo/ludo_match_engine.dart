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
  String get currentPlayerName => game.currentPlayer.name;

  @override
  bool get currentIsBot => game.currentPlayer.isBot;

  /// The pacing to restore when fast-forward ends; null while not fast.
  List<Duration>? _paced;

  @override
  set fastForward(bool on) {
    if (on && _paced == null) {
      _paced = [
        game.rollRevealDelay,
        game.stepDelay,
        game.enterDelay,
        game.homeLeapDelay,
        game.captureDelay,
        game.noMoveLinger,
      ];
      // Zero delays also make the board snap instead of animate.
      game
        ..rollRevealDelay = Duration.zero
        ..stepDelay = Duration.zero
        ..enterDelay = Duration.zero
        ..homeLeapDelay = Duration.zero
        ..captureDelay = Duration.zero
        ..noMoveLinger = Duration.zero;
    } else if (!on && _paced != null) {
      final p = _paced!;
      game
        ..rollRevealDelay = p[0]
        ..stepDelay = p[1]
        ..enterDelay = p[2]
        ..homeLeapDelay = p[3]
        ..captureDelay = p[4]
        ..noMoveLinger = p[5];
      _paced = null;
    }
  }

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

  @override
  bool isOut(String playerId) => game.isOut(playerId);

  @override
  bool hasLeft(String playerId) => game.hasLeft(playerId);

  @override
  void applyForfeit(String playerId) => game.forfeit(playerId);
}
