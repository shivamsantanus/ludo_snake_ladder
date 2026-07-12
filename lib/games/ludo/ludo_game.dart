import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/dice.dart';
import '../../core/game_event.dart';
import '../../core/game_storage.dart';
import '../../core/models/player.dart';
import 'ludo_models.dart';

/// Game state for Ludo: 4 tokens per player, roll a 6 to leave the yard,
/// captures send an opponent token back to their yard (except on safe
/// cells), and rolling a 6 or landing a capture grants an extra turn.
/// Three 6s in a row forfeits the turn.
class LudoGame extends ChangeNotifier {
  final List<Player> players;
  final Map<String, LudoColor> playerColors;
  final Map<String, List<LudoToken>> tokens;
  final Dice dice;

  int currentPlayerIndex = 0;
  int lastRoll = 0;
  int _consecutiveSixes = 0;
  List<LudoToken> movableTokens = [];
  String? winnerId;
  String message = '';

  /// True while a no-move roll is held on screen before the turn passes. Blocks
  /// a fresh roll during the pause so the die stays disabled (see [rollDice]).
  bool isResolving = false;

  /// How long to hold on the settled die (and the "no valid move" / forfeit
  /// message) before the turn silently passes to the next player. Without it
  /// the player index advanced the instant a no-move roll resolved, so you
  /// never saw what you rolled or why the turn ended — it just skipped. The
  /// value comfortably covers the die's ~600ms roll animation plus reading
  /// time. Mutable so tests can zero it out.
  Duration noMoveLinger = const Duration(milliseconds: 1300);

  /// Fire-once "turning point" signals (capture, win) for the audio layer.
  /// Broadcast so a screen can listen without the game caring who's attached.
  final StreamController<GameEvent> _events =
      StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  LudoGame(this.players, {Dice? dice})
      : dice = dice ?? Dice(),
        playerColors = {
          for (var i = 0; i < players.length; i++) players[i].id: LudoColor.values[i],
        },
        tokens = {} {
    for (final p in players) {
      final color = playerColors[p.id]!;
      tokens[p.id] = List.generate(4, (i) => LudoToken(color: color, id: i));
    }
    message = "${currentPlayer.name}'s turn — roll the dice";
  }

  Player get currentPlayer => players[currentPlayerIndex];

  LudoColor get currentColor => playerColors[currentPlayer.id]!;

  List<LudoToken> get currentTokens => tokens[currentPlayer.id]!;

  Future<void> rollDice() async {
    if (winnerId != null || movableTokens.isNotEmpty || isResolving) return;

    lastRoll = dice.roll();
    _consecutiveSixes = lastRoll == 6 ? _consecutiveSixes + 1 : 0;

    if (_consecutiveSixes == 3) {
      message = '${currentPlayer.name} rolled three 6s in a row — turn forfeited';
      _consecutiveSixes = 0;
      await _lingerThenAdvance();
      return;
    }

    movableTokens = _movableTokensFor(currentTokens, lastRoll);

    if (movableTokens.isEmpty) {
      message = '${currentPlayer.name} rolled $lastRoll — no valid move';
      if (lastRoll == 6) {
        // A 6 with no legal move keeps the turn (roll again), so nothing gets
        // skipped — the die and message stay put for the same player.
        _endTurn(forceAdvance: false);
      } else {
        // Turn is about to pass with no visible move: hold on the die first.
        await _lingerThenAdvance();
      }
      return;
    }

    if (movableTokens.length == 1) {
      _moveToken(movableTokens.first);
    } else {
      message = '${currentPlayer.name} rolled $lastRoll — choose a token to move';
      notifyListeners();
    }
  }

  void selectToken(LudoToken token) {
    if (!movableTokens.contains(token)) return;
    _moveToken(token);
  }

  List<LudoToken> _movableTokensFor(List<LudoToken> tokens, int roll) {
    return tokens.where((t) {
      if (t.isHome) return false;
      if (t.isInYard) return roll == 6;
      return t.steps + roll <= totalStepsToFinish;
    }).toList();
  }

  void _moveToken(LudoToken token) {
    final wasInYard = token.isInYard;
    token.steps = wasInYard ? 1 : token.steps + lastRoll;
    movableTokens = [];

    var captured = false;
    final landedIndex = token.sharedIndex;
    if (landedIndex != null && !safeCells.contains(landedIndex)) {
      for (final entry in tokens.entries) {
        if (entry.key == currentPlayer.id) continue;
        for (final other in entry.value) {
          if (other.sharedIndex == landedIndex) {
            other.steps = 0;
            captured = true;
          }
        }
      }
    }

    if (captured) _events.add(GameEvent.capture);

    if (currentTokens.every((t) => t.isHome)) {
      winnerId = currentPlayer.id;
      message = '${currentPlayer.name} wins!';
      _events.add(GameEvent.win);
      notifyListeners();
      return;
    }

    if (captured) {
      message = '${currentPlayer.name} captured a token — roll again';
    } else if (lastRoll == 6) {
      message = '${currentPlayer.name} rolled a 6 — roll again';
    }

    _endTurn(forceAdvance: lastRoll != 6 && !captured);
  }

  void _endTurn({required bool forceAdvance}) {
    movableTokens = [];
    if (forceAdvance) {
      currentPlayerIndex = (currentPlayerIndex + 1) % players.length;
      _consecutiveSixes = 0;
      message = "${currentPlayer.name}'s turn — roll the dice";
    }
    notifyListeners();
  }

  /// Show the settled die + the "no valid move" / forfeit message, hold for
  /// [noMoveLinger] so the player can read what they rolled, then pass the
  /// turn. [isResolving] blocks a fresh roll during the pause.
  Future<void> _lingerThenAdvance() async {
    isResolving = true;
    notifyListeners();
    await Future<void>.delayed(noMoveLinger);
    isResolving = false;
    _endTurn(forceAdvance: true);
  }

  /// Number of a player's tokens that have reached home (0–4). Used for the
  /// end-of-game standings.
  int tokensHome(String playerId) =>
      tokens[playerId]!.where((t) => t.isHome).length;

  /// Restart with the same players: every token back in its yard, first player
  /// to move, no winner. Used by "Rematch" on the results screen.
  void reset() {
    currentPlayerIndex = 0;
    lastRoll = 0;
    _consecutiveSixes = 0;
    movableTokens = [];
    isResolving = false;
    winnerId = null;
    for (final list in tokens.values) {
      for (final t in list) {
        t.steps = 0;
      }
    }
    message = "${currentPlayer.name}'s turn — roll the dice";
    notifyListeners();
  }

  // --- Persistence ---------------------------------------------------------

  /// Serialize the resumable state. Transient fields (`movableTokens`,
  /// `isResolving`) are intentionally omitted: a save only ever happens at a
  /// stable point, and on restore the player simply rolls again.
  Map<String, dynamic> toJson() => {
        'currentPlayerIndex': currentPlayerIndex,
        'lastRoll': lastRoll,
        'consecutiveSixes': _consecutiveSixes,
        'winnerId': winnerId,
        'message': message,
        'tokens': {
          for (final e in tokens.entries)
            e.key: e.value.map((t) => t.steps).toList(),
        },
      };

  /// Rebuild a game from [toJson] output. Falls back to a fresh game's values
  /// for anything missing so an older/partial save can't crash the restore.
  factory LudoGame.fromJson(List<Player> players, Map<String, dynamic> json,
      {Dice? dice}) {
    final game = LudoGame(players, dice: dice);
    game.currentPlayerIndex =
        (json['currentPlayerIndex'] as int?)?.clamp(0, players.length - 1) ?? 0;
    game.lastRoll = json['lastRoll'] as int? ?? 0;
    game._consecutiveSixes = json['consecutiveSixes'] as int? ?? 0;
    game.winnerId = json['winnerId'] as String?;
    game.message = json['message'] as String? ?? game.message;
    final saved = (json['tokens'] as Map?)?.cast<String, dynamic>() ?? {};
    saved.forEach((playerId, steps) {
      final list = game.tokens[playerId];
      if (list == null) return;
      final values = (steps as List).map((e) => e as int).toList();
      for (var i = 0; i < list.length && i < values.length; i++) {
        list[i].steps = values[i];
      }
    });
    return game;
  }

  SavedGameEnvelope toEnvelope() => SavedGameEnvelope(
        gameType: GameStorage.ludo,
        players: players,
        game: toJson(),
      );

  @override
  void dispose() {
    _events.close();
    super.dispose();
  }
}
