import 'dart:async';
import 'dart:math' as math;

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
///
/// Placements (F16): a player who gets all 4 tokens home takes the next place
/// ([finishOrder]) and drops out of the turn order; the rest play on until one
/// is left, who comes last. [winnerId] (1st place) is set only when the match
/// is over, so [winnerId] != null still means "finished". With 2 players the
/// first finish ends it, as before.
class LudoGame extends ChangeNotifier {
  final List<Player> players;

  /// Each player's seat. A [LudoColor] here is a place on the board (entry
  /// cell, home lane, yard), not what the player looks like: the colour a
  /// seat is painted in is the screen's business (`LudoView`, F18).
  final Map<String, LudoColor> playerColors;
  final Map<String, List<LudoToken>> tokens;
  final Dice dice;

  int currentPlayerIndex = 0;
  int lastRoll = 0;
  List<LudoToken> movableTokens = [];
  String? winnerId;
  String message = '';

  /// Player ids in the order they got all 4 tokens home: 1st, 2nd, … The last
  /// player left never finishes, so is not in here (see [ranking]).
  final List<String> finishOrder = [];

  /// Per player, token ids in the order they reached home, so each token keeps
  /// its own slot in its colour's centre triangle (F16).
  final Map<String, List<int>> homeOrder = {};

  /// Per player, how many opponent tokens they have sent back to the yard
  /// (F17: the player card's captures tag). Online it builds up the same on
  /// every device, since each one replays the same moves.
  final Map<String, int> captures = {};

  /// Seats removed from an online match for being away too long (F15), in
  /// the order they left. Their tokens leave the board and they skip every
  /// turn; see [forfeit].
  final List<String> forfeited = [];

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

  /// The chance in an easy bot's picks (F4). Replace it to seed a test.
  math.Random botRandom = math.Random();

  Timer? _autoMoveTimer;

  /// Fire-once signals (roll, each hop, out of the yard, home, capture,
  /// place, win) for the audio and haptics layer.
  /// Broadcast so a screen can listen without the game caring who's attached.
  final StreamController<GameEvent> _events =
      StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  LudoGame(this.players, {Dice? dice})
      : dice = dice ?? Dice(),
        playerColors = {
          for (var i = 0; i < players.length; i++)
            players[i].id: seatsFor(players.length)[i],
        },
        tokens = {} {
    for (final p in players) {
      final color = playerColors[p.id]!;
      tokens[p.id] = List.generate(4, (i) => LudoToken(color: color, id: i));
      homeOrder[p.id] = [];
      captures[p.id] = 0;
    }
    message = "${currentPlayer.name}'s turn — roll the dice";
  }

  /// The seats a match of [count] players takes, in player order. Two
  /// players sit on opposite corners (red and yellow), as in real Ludo, so
  /// neither starts right behind the other (F18); three or four fill the
  /// seats in order.
  static List<LudoColor> seatsFor(int count) => count == 2
      ? const [LudoColor.red, LudoColor.yellow]
      : LudoColor.values.sublist(0, count.clamp(0, 4));

  Player get currentPlayer => players[currentPlayerIndex];

  LudoColor get currentColor => playerColors[currentPlayer.id]!;

  List<LudoToken> get currentTokens => tokens[currentPlayer.id]!;

  /// Whether [playerId]'s seat is out of the turn order: it has finished (has
  /// a place) or left the match ([forfeit]). The one rule every turn pass
  /// goes through ([_endTurn]).
  bool isOut(String playerId) =>
      finishOrder.contains(playerId) || forfeited.contains(playerId);

  /// Whether [playerId] was removed from the match ([forfeit]).
  bool hasLeft(String playerId) => forfeited.contains(playerId);

  /// Remove [playerId] from the match (online, F15: their device was away
  /// too long). Their tokens leave the board, the turn order skips them, and
  /// if they held the turn it passes on. When only one player is left
  /// playing the match ends: the first finisher wins, or that last player if
  /// nobody has finished.
  ///
  /// Only call it at a settled point (a roll or a token choice is awaited),
  /// as `MatchSync` does: mid-move, the move in progress would still pass
  /// the turn afterwards.
  void forfeit(String playerId) {
    if (winnerId != null || isOut(playerId) || !tokens.containsKey(playerId)) {
      return;
    }
    final name = players.firstWhere((p) => p.id == playerId).name;
    forfeited.add(playerId);
    for (final t in tokens[playerId]!) {
      t.steps = 0;
    }
    homeOrder[playerId]!.clear();

    final left = [for (final p in players) if (!isOut(p.id)) p];
    if (left.length <= 1) {
      _autoMoveTimer?.cancel();
      movableTokens = [];
      winnerId = finishOrder.isNotEmpty
          ? finishOrder.first
          : left.isNotEmpty
              ? left.first.id
              : playerId; // unreachable: a match always has 2+ seats
      final winner = players.firstWhere((p) => p.id == winnerId);
      message = '${winner.name} wins!';
      _events.add(GameEvent.win);
      notifyListeners();
      return;
    }
    if (currentPlayer.id == playerId) {
      _endTurn(forceAdvance: true);
    }
    message = "$name left the match — ${currentPlayer.name}'s turn";
    notifyListeners();
  }

  /// [playerId]'s place (1 = first) once they have finished, else null.
  int? placeOf(String playerId) {
    final i = finishOrder.indexOf(playerId);
    return i < 0 ? null : i + 1;
  }

  /// Where [token] sits among its colour's finished tokens (0–3), or null if
  /// it isn't home. Tokens restored home without an order fall back to id
  /// order after the known ones.
  int? homeSlot(LudoToken token) {
    if (!token.isHome) return null;
    final owner = playerColors.entries
        .firstWhere((e) => e.value == token.color)
        .key;
    final order = homeOrder[owner] ?? const [];
    final i = order.indexOf(token.id);
    if (i >= 0) return i;
    final unordered = [
      for (final t in tokens[owner]!)
        if (t.isHome && !order.contains(t.id)) t.id
    ]..sort();
    return order.length + unordered.indexOf(token.id);
  }

  /// Every player, best first: the finishers in [finishOrder], then the rest
  /// by tokens home, then by total steps travelled (a stable sort, so seat
  /// order breaks any tie left), then those who left the match, the last to
  /// leave first.
  List<Player> get ranking {
    final done = [
      for (final id in finishOrder) players.firstWhere((p) => p.id == id)
    ];
    int steps(Player p) =>
        tokens[p.id]!.fold(0, (sum, t) => sum + t.steps);
    final rest = [
      for (final p in players)
        if (!isOut(p.id)) p
    ];
    final gone = [
      for (final id in forfeited.reversed) players.firstWhere((p) => p.id == id)
    ];
    // List.sort isn't stable: sort indices with seat order as the last key.
    final seat = {for (var i = 0; i < players.length; i++) players[i].id: i};
    rest.sort((a, b) {
      final home = tokensHome(b.id).compareTo(tokensHome(a.id));
      if (home != 0) return home;
      final s = steps(b).compareTo(steps(a));
      return s != 0 ? s : seat[a.id]!.compareTo(seat[b.id]!);
    });
    return [...done, ...rest, ...gone];
  }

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
    _events.add(GameEvent.diceRoll);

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

  /// Picks which of [candidates] to auto-play: a bot at its own level (F4),
  /// an idle human by the normal priority ladder (capture › release › cross
  /// home › advance) — see [chooseLudoToken].
  LudoToken _autoPickToken(List<LudoToken> candidates) => chooseLudoToken(
        movable: candidates,
        roll: lastRoll,
        opponentTokens: _opponentTokens,
        level: currentPlayer.isBot ? currentPlayer.botLevel : BotLevel.normal,
        random: botRandom,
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
      _events.add(GameEvent.tokenOut);
      notifyListeners();
      await Future<void>.delayed(enterDelay);
    } else {
      for (var s = token.steps + 1; s <= targetSteps; s++) {
        token.steps = s;
        // Its home slot is known as it leaps, so the leap lands on it.
        if (s == totalStepsToFinish) homeOrder[currentPlayer.id]!.add(token.id);
        _events.add(
            s == totalStepsToFinish ? GameEvent.tokenHome : GameEvent.step);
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
      captures[currentPlayer.id] =
          (captures[currentPlayer.id] ?? 0) + capturedTokens.length;
      // Now, as the hit lands: after [captureDelay] the sound and the buzz
      // would trail the whole knock-out flight.
      _events.add(GameEvent.capture);
      notifyListeners();
      await Future<void>.delayed(captureDelay);
    }

    isAnimating = false;

    if (currentTokens.every((t) => t.isHome)) {
      finishOrder.add(currentPlayer.id);
      final left = players.where((p) => !isOut(p.id)).length;
      if (left <= 1) {
        // Only one (or nobody) left to play: the match is over.
        winnerId = finishOrder.first;
        final winner = players.firstWhere((p) => p.id == winnerId);
        message = '${winner.name} wins!';
        _events.add(GameEvent.win);
        notifyListeners();
        return;
      }
      // A place, and the rest play on. The finisher's extra roll (a 6, a
      // capture, a token home) is dropped: the turn passes.
      final finisher = currentPlayer.name;
      _events.add(GameEvent.placed);
      _endTurn(forceAdvance: true);
      message = '$finisher finished ${_ordinal(finishOrder.length)} — '
          "${currentPlayer.name}'s turn";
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
      // Next seat still in the turn order ([isOut] skips finished seats).
      for (var i = 1; i <= players.length; i++) {
        final next = (currentPlayerIndex + i) % players.length;
        if (!isOut(players[next].id)) {
          currentPlayerIndex = next;
          break;
        }
      }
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

  /// Number of a player's tokens out on the board: left the yard, not yet
  /// home (0–4).
  int tokensInPlay(String playerId) =>
      tokens[playerId]!.where((t) => !t.isInYard && !t.isHome).length;

  static String _ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };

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
    finishOrder.clear();
    forfeited.clear();
    for (final order in homeOrder.values) {
      order.clear();
    }
    captures.updateAll((_, __) => 0);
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
        'finishOrder': finishOrder,
        'forfeited': forfeited,
        'homeOrder': homeOrder,
        'captures': captures,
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
    // F16 fields; an older save has neither (its finished match has only a
    // winner, so that winner is 1st).
    for (final id in (json['finishOrder'] as List?) ?? const []) {
      if (id is String && game.tokens.containsKey(id)) {
        game.finishOrder.add(id);
      }
    }
    if (game.finishOrder.isEmpty && game.winnerId != null) {
      game.finishOrder.add(game.winnerId!);
    }
    // F15; only an online match has any.
    for (final id in (json['forfeited'] as List?) ?? const []) {
      if (id is String &&
          game.tokens.containsKey(id) &&
          !game.forfeited.contains(id)) {
        game.forfeited.add(id);
      }
    }
    final homes = (json['homeOrder'] as Map?)?.cast<String, dynamic>() ?? {};
    homes.forEach((playerId, ids) {
      final order = game.homeOrder[playerId];
      if (order == null || ids is! List) return;
      for (final id in ids) {
        if (id is int && id >= 0 && id < 4 && !order.contains(id)) {
          order.add(id);
        }
      }
    });
    // F17; an older save has none, so every count starts at 0.
    final caught = (json['captures'] as Map?)?.cast<String, dynamic>() ?? {};
    caught.forEach((playerId, n) {
      if (game.captures.containsKey(playerId) && n is int && n >= 0) {
        game.captures[playerId] = n;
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
