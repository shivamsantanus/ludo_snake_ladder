import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/dice.dart';
import '../../core/game_event.dart';
import '../../core/game_storage.dart';
import '../../core/models/player.dart';
import 'ludo_models.dart';
import 'ludo_strategy.dart';

/// Game state for Ludo: 4 tokens per player, roll a 6 to leave the yard,
/// captures send an opponent token back to their yard (except on safe
/// cells), and rolling a 6, landing a capture, or bringing a token all the way
/// home grants an extra turn — a 6 always rolls again, however many come up in
/// a row.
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
  /// thing at a time". Comfortably covers [DiceWidget]'s ~800ms toss-and-bounce
  /// roll plus a short beat so the stop reads before the step. Mutable so tests
  /// can zero it out.
  Duration rollRevealDelay = const Duration(milliseconds: 950);

  /// Time per cell of a move. The board plays each cell as one low hop that
  /// lasts exactly this long, with no rest between hops, so a roll of 4 reads
  /// as one quick skipping run (F14 "Skip"). The board reads this value, so
  /// engine and animation stay in step (online devices replay the same
  /// delays). Mutable so tests can zero it out.
  Duration stepDelay = const Duration(milliseconds: 130);

  /// How long a token's leap out of the yard onto its start cell takes (F14
  /// "Leap"): the board plays a high arc over this time, and the turn waits
  /// for it. Mutable so tests can zero it out.
  Duration enterDelay = const Duration(milliseconds: 450);

  /// How long the last hop into the centre takes: a bigger leap than a normal
  /// cell, ending in a gold burst (F14). Replaces [stepDelay] for that cell.
  /// Mutable so tests can zero it out.
  Duration homeLeapDelay = const Duration(milliseconds: 360);

  /// How long a captured token's knock-out takes: a short jolt on its cell,
  /// then one spinning arc straight back to its yard slot (F14). The board
  /// plays it over this time. Mutable so tests can zero it out.
  Duration captureDelay = const Duration(milliseconds: 720);

  /// How long to hold on the settled die (and the "no valid move" message)
  /// before the turn silently passes to the next player. Without it
  /// the player index advanced the instant a no-move roll resolved, so you
  /// never saw what you rolled or why the turn ended — it just skipped. The
  /// value comfortably covers the die's ~600ms roll animation plus reading
  /// time. Mutable so tests can zero it out.
  Duration noMoveLinger = const Duration(milliseconds: 1300);

  /// How long a "choose a token" prompt waits for a tap before auto-picking
  /// one, mirroring the dice's own auto-roll-on-inactivity. Matches the Ludo
  /// screen's 10 s human auto-roll so both idle-timeouts feel the same (the
  /// player card's edge timer runs down over either). Mutable so tests can
  /// zero it out.
  Duration autoMoveAfter = const Duration(seconds: 10);

  /// How long a **bot** seat pauses on a multi-token choice before playing —
  /// short "thinking" beat rather than the full human [autoMoveAfter]. Mutable
  /// so tests can zero it out.
  Duration botMoveDelay = const Duration(milliseconds: 700);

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

  /// True when [rollDice] would be accepted right now.
  bool get canRoll =>
      winnerId == null &&
      movableTokens.isEmpty &&
      !isResolving &&
      !isAnimating;

  /// True while the current player must pick which token to move.
  bool get awaitingTokenChoice => movableTokens.isNotEmpty && !isAnimating;

  /// Roll for the current player. [forceRoll] replays a roll decided elsewhere
  /// (online play: the host's real die) instead of rolling this device's own
  /// [dice], so every device's engine advances identically.
  Future<void> rollDice({int? forceRoll}) async {
    if (!canRoll) return;

    lastRoll = forceRoll ?? dice.roll();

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

  /// The current player's token with [id], if it is a legal choice right now.
  LudoToken? movableTokenById(int id) {
    for (final t in movableTokens) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The token the shared strategy would play for the current choice — what a
  /// bot (or an idle human's timeout) picks. Only meaningful while
  /// [awaitingTokenChoice].
  LudoToken autoPickToken() => _autoPickToken(movableTokens);

  /// Whether this engine auto-plays a multi-token choice on its own timer.
  /// Online play turns it off: every device runs its own engine copy, so the
  /// timer would fire on all of them at once. The one device that owns the
  /// turn decides instead and broadcasts the choice (see `MatchSync`).
  bool autoMoveEnabled = true;

  /// Holds the auto-move timer while the screen has the match on hold (the
  /// "Leave the game?" dialog is open), so a bot or an idle human's timeout
  /// doesn't keep playing behind it. Un-pausing re-arms a pending choice with
  /// a fresh full delay.
  bool get autoMovePaused => _autoMovePaused;
  bool _autoMovePaused = false;
  set autoMovePaused(bool paused) {
    if (paused == _autoMovePaused) return;
    _autoMovePaused = paused;
    if (paused) {
      _autoMoveTimer?.cancel();
      _autoMoveTimer = null;
    } else if (movableTokens.length > 1 && winnerId == null) {
      _scheduleAutoMove();
    }
  }

  /// Auto-plays a multi-token choice instead of blocking the game on a tap that
  /// never comes. For a **bot** seat this is how it moves (a short [botMoveDelay]
  /// "thinking" beat); for a **human** it's the inactivity fallback (the longer
  /// [autoMoveAfter]). Either way the token is picked by the same strategy.
  void _scheduleAutoMove() {
    _autoMoveTimer?.cancel();
    if (!autoMoveEnabled || _autoMovePaused) return;
    final delay = currentPlayer.isBot ? botMoveDelay : autoMoveAfter;
    _autoMoveTimer = Timer(delay, () {
      if (movableTokens.length > 1) _moveToken(_autoPickToken(movableTokens));
    });
  }

  /// Every token NOT owned by the player to move — used by the strategy to
  /// spot captures.
  Iterable<LudoToken> get _opponentTokens => tokens.entries
      .where((e) => e.key != currentPlayer.id)
      .expand((e) => e.value);

  /// Picks which of [candidates] to auto-play (bot turn or idle human), by the
  /// shared priority ladder (capture › release › cross home › advance) — see
  /// [chooseLudoToken].
  LudoToken _autoPickToken(List<LudoToken> candidates) => chooseLudoToken(
        movable: candidates,
        roll: lastRoll,
        opponentTokens: _opponentTokens,
      );

  List<LudoToken> _movableTokensFor(List<LudoToken> tokens, int roll) {
    return tokens.where((t) {
      if (t.isHome) return false;
      if (t.isInYard) return roll == 6;
      return t.steps + roll <= totalStepsToFinish;
    }).toList();
  }

  /// Moves [token] toward its landing square one cell at a time (so a roll of
  /// e.g. 4 plays as four visible hops instead of the token teleporting
  /// straight to its new cell), then knocks any captured token back to its
  /// yard. Each wait matches the board's animation of that step.
  Future<void> _moveToken(LudoToken token) async {
    final wasInYard = token.isInYard;
    final targetSteps = wasInYard ? 1 : token.steps + lastRoll;
    movableTokens = [];
    isAnimating = true;
    notifyListeners();

    if (wasInYard) {
      token.steps = 1;
      notifyListeners();
      await Future<void>.delayed(enterDelay);
    } else {
      for (var s = token.steps + 1; s <= targetSteps; s++) {
        token.steps = s;
        notifyListeners();
        await Future<void>.delayed(
            s == totalStepsToFinish ? homeLeapDelay : stepDelay);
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
      // Knocked straight back to the yard in one go; the board flies it there.
      for (final other in capturedTokens) {
        other.steps = 0;
      }
      notifyListeners();
      await Future<void>.delayed(captureDelay);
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

    // Bringing a token all the way home (into the centre) earns another roll,
    // like a 6 or a capture. The all-tokens-home win returns above, so this
    // only fires while the player still has tokens left to bring home.
    final reachedHome = token.isHome;

    if (captured) {
      message = '${currentPlayer.name} captured a token — roll again';
    } else if (reachedHome) {
      message = '${currentPlayer.name} got a token home — roll again';
    } else if (lastRoll == 6) {
      message = '${currentPlayer.name} rolled a 6 — roll again';
    }

    _endTurn(forceAdvance: lastRoll != 6 && !captured && !reachedHome);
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
