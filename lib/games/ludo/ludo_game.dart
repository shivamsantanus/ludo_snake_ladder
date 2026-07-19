import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/dice.dart';
import '../../core/game_event.dart';
import '../../core/game_storage.dart';
import '../../core/models/player.dart';
import 'ludo_models.dart';

/// Game state for Ludo: 4 tokens per player, roll a 6 to leave the yard,
/// captures send an opponent token back to their yard (except on safe
/// cells), and rolling a 6 or landing a capture grants an extra turn — a 6
/// always rolls again, however many come up in a row.
class LudoGame extends ChangeNotifier {
  final List<Player> players;
  final Map<String, LudoColor> playerColors;
  final Map<String, List<LudoToken>> tokens;
  final Dice dice;

  int currentPlayerIndex = 0;
  int lastRoll = 0;
  List<LudoToken> movableTokens = [];
  String? winnerId;
  String message = '';

  /// True while a no-move roll is held on screen before the turn passes. Blocks
  /// a fresh roll during the pause so the die stays disabled (see [rollDice]).
  bool isResolving = false;

  /// True while a token is hopping cell-by-cell toward its landing square.
  /// Blocks a fresh roll mid-hop, same reasoning as [isResolving].
  bool isAnimating = false;

  /// How long to hold after a roll before the token reacts, so the die finishes
  /// its spin and visibly settles on the number before anything moves — "one
  /// thing at a time". Comfortably covers [DiceWidget]'s ~600ms roll animation
  /// plus a short beat so the stop reads before the step. Mutable so tests can
  /// zero it out.
  Duration rollRevealDelay = const Duration(milliseconds: 750);

  /// Pause between each single-cell hop of a move, so a roll of e.g. 4 plays
  /// as four clearly separate hops along the path instead of the token's
  /// position jumping (or sliding continuously) from its old cell to its new
  /// one. Kept comfortably longer than the board's ~150ms per-hop glide so each
  /// step lands and rests before the next begins — otherwise consecutive hops
  /// blur into one fast slide you can't follow. Mutable so tests can zero it.
  Duration stepDelay = const Duration(milliseconds: 300);

  /// Pause between each single-cell hop of a captured token's retreat to its
  /// yard. Quicker than [stepDelay]: a capture can send a token back as many
  /// as ~50 cells, and retreating at the same pace as a normal move would
  /// take far too long. Mutable so tests can zero it out.
  Duration captureStepDelay = const Duration(milliseconds: 35);

  /// How long to hold on the settled die (and the "no valid move" message)
  /// before the turn silently passes to the next player. Without it
  /// the player index advanced the instant a no-move roll resolved, so you
  /// never saw what you rolled or why the turn ended — it just skipped. The
  /// value comfortably covers the die's ~600ms roll animation plus reading
  /// time. Mutable so tests can zero it out.
  Duration noMoveLinger = const Duration(milliseconds: 1300);

  /// How long a "choose a token" prompt waits for a tap before auto-picking
  /// one, mirroring the dice's own auto-roll-on-inactivity. Matches
  /// [DiceWidget]'s `autoRollAfter` so both idle-timeouts feel the same.
  /// Mutable so tests can zero it out.
  Duration autoMoveAfter = const Duration(seconds: 5);

  Timer? _autoMoveTimer;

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
    if (winnerId != null || movableTokens.isNotEmpty || isResolving || isAnimating) {
      return;
    }

    lastRoll = dice.roll();

    // One thing at a time: hold while the die finishes rolling and visibly
    // settles on the number before any token reacts. `isAnimating` blocks a
    // second roll during the hold and keeps a save from being written mid-roll.
    isAnimating = true;
    notifyListeners();
    await Future<void>.delayed(rollRevealDelay);
    isAnimating = false;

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
      _scheduleAutoMove();
    }
  }

  void selectToken(LudoToken token) {
    if (!movableTokens.contains(token)) return;
    _autoMoveTimer?.cancel();
    _moveToken(token);
  }

  /// Mirrors the dice's own auto-roll-on-inactivity: if a "choose a token"
  /// prompt sits untouched for [autoMoveAfter], pick one automatically
  /// instead of blocking the game on a tap that never comes.
  void _scheduleAutoMove() {
    _autoMoveTimer?.cancel();
    _autoMoveTimer = Timer(autoMoveAfter, () {
      if (movableTokens.length > 1) _moveToken(_autoPickToken(movableTokens));
    });
  }

  /// Picks which token an idle auto-move should play, favouring the token
  /// that best uses the roll rather than just the first candidate:
  /// 1. A token already on the board and NOT parked on a safe cell — making
  ///    progress with (and clearing the exposure of) a token already in play
  ///    beats leaving it exposed.
  /// 2. A token on the board but currently on a safe cell — only nudged if
  ///    nothing better is available, since moving it gives up its shelter.
  /// 3. A fresh token out of the yard — last resort, only when every token
  ///    already in play is unable to move this roll.
  LudoToken _autoPickToken(List<LudoToken> candidates) {
    bool onSafeCell(LudoToken t) {
      final idx = t.sharedIndex;
      return idx != null && safeCells.contains(idx);
    }

    final exposed = candidates.where((t) => !t.isInYard && !onSafeCell(t));
    if (exposed.isNotEmpty) return exposed.first;

    final onBoard = candidates.where((t) => !t.isInYard);
    if (onBoard.isNotEmpty) return onBoard.first;

    return candidates.first;
  }

  List<LudoToken> _movableTokensFor(List<LudoToken> tokens, int roll) {
    return tokens.where((t) {
      if (t.isHome) return false;
      if (t.isInYard) return roll == 6;
      return t.steps + roll <= totalStepsToFinish;
    }).toList();
  }

  /// Moves [token] toward its landing square one cell at a time (so a roll of
  /// e.g. 4 plays as four visible hops instead of the token teleporting
  /// straight to its new cell), then sends any captured token back the same
  /// way it came.
  Future<void> _moveToken(LudoToken token) async {
    final wasInYard = token.isInYard;
    final targetSteps = wasInYard ? 1 : token.steps + lastRoll;
    movableTokens = [];
    isAnimating = true;
    notifyListeners();

    if (wasInYard) {
      token.steps = 1;
    } else {
      for (var s = token.steps + 1; s <= targetSteps; s++) {
        token.steps = s;
        notifyListeners();
        await Future<void>.delayed(stepDelay);
      }
    }

    var captured = false;
    final landedIndex = token.sharedIndex;
    final capturedTokens = <LudoToken>[];
    if (landedIndex != null && !safeCells.contains(landedIndex)) {
      for (final entry in tokens.entries) {
        if (entry.key == currentPlayer.id) continue;
        for (final other in entry.value) {
          if (other.sharedIndex == landedIndex) {
            capturedTokens.add(other);
            captured = true;
          }
        }
      }
    }

    if (capturedTokens.isNotEmpty) {
      await Future.wait(capturedTokens.map(_sendTokenToYard));
    }

    isAnimating = false;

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

  /// Retreats a captured token back to its yard one cell at a time, back
  /// along the same path it travelled, instead of teleporting it home.
  Future<void> _sendTokenToYard(LudoToken other) async {
    for (var s = other.steps - 1; s >= 0; s--) {
      other.steps = s;
      notifyListeners();
      if (s > 0) await Future<void>.delayed(captureStepDelay);
    }
  }

  void _endTurn({required bool forceAdvance}) {
    _autoMoveTimer?.cancel();
    movableTokens = [];
    // Clear the settled roll so the die returns to a blank "roll me" face for
    // the next roll, rather than carrying the just-played number over (which,
    // recoloured for the next player, reads as if they'd already rolled it).
    lastRoll = 0;
    if (forceAdvance) {
      currentPlayerIndex = (currentPlayerIndex + 1) % players.length;
      message = "${currentPlayer.name}'s turn — roll the dice";
    }
    notifyListeners();
  }

  /// Show the settled die + the "no valid move" message, hold for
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
    _autoMoveTimer?.cancel();
    currentPlayerIndex = 0;
    lastRoll = 0;
    movableTokens = [];
    isResolving = false;
    isAnimating = false;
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
    _autoMoveTimer?.cancel();
    _events.close();
    super.dispose();
  }
}
