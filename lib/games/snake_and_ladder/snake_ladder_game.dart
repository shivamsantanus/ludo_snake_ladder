import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/dice.dart';
import '../../core/game_event.dart';
import '../../core/game_storage.dart';
import '../../core/models/player.dart';
import '../../core/turn_manager.dart';
import 'snake_ladder_board.dart';

/// Game state for Snakes & Ladders. Ludo-style entry: roll a 1 to leave the
/// start house; rolling a 1 also grants an extra turn. Landing past 100 is
/// ignored (you must land exactly on 100 to finish). The board is randomised
/// per match.
///
/// Places (F19, as Ludo's F16): the first player to reach 100 takes 1st place
/// ([finishOrder]), their token stays on 100 and they drop out of the turn
/// order; the rest play on for 2nd, 3rd… until one is left, who comes last.
/// [winnerId] (1st place) is set only when the match is over, so
/// [winnerId] != null still means "finished". With 2 players the first to
/// 100 ends it at once, as before.
class SnakeLadderGame extends ChangeNotifier {
  final TurnManager turnManager;
  final Dice dice;
  final Map<String, int> positions;
  int lastRoll = 0;
  String? winnerId;

  /// Players who reached 100, in the order they got there (1st, 2nd, …).
  /// A player who left never finishes, so is not in here (see [ranking]).
  final List<String> finishOrder = [];

  /// [playerId]'s place (1 = first) once they have finished, else null.
  int? placeOf(String playerId) {
    final i = finishOrder.indexOf(playerId);
    return i < 0 ? null : i + 1;
  }

  /// Whether [playerId]'s seat is out of the turn order: it has finished (has
  /// a place) or left the match ([forfeit]).
  bool isOut(String playerId) =>
      finishOrder.contains(playerId) || forfeited.contains(playerId);

  /// Every player, best first: the finishers in [finishOrder], then the rest
  /// furthest up the board first (seat order breaks a tie), then those who
  /// left the match, the last to leave first.
  List<Player> get ranking {
    Player byId(String id) => players.firstWhere((p) => p.id == id);
    final seat = {for (var i = 0; i < players.length; i++) players[i].id: i};
    final rest = [
      for (final p in players)
        if (!isOut(p.id)) p
    ]..sort((a, b) {
        final by = positions[b.id]!.compareTo(positions[a.id]!);
        return by != 0 ? by : seat[a.id]!.compareTo(seat[b.id]!);
      });
    return [
      for (final id in finishOrder) byId(id),
      ...rest,
      for (final id in forfeited.reversed) byId(id),
    ];
  }

  /// Seats removed from an online match for being away too long (F15), in
  /// the order they left. Their piece leaves the board and they skip every
  /// turn; see [forfeit].
  final List<String> forfeited = [];

  /// Whether [playerId] was removed from the match ([forfeit]).
  bool hasLeft(String playerId) => forfeited.contains(playerId);

  /// The snakes/ladders for THIS match. Randomised per game (and re-randomised
  /// on [reset]/rematch) unless a fixed [layout] was supplied (tests).
  final Random _rng;
  final BoardLayout? _fixedLayout;
  BoardLayout _layout;
  Map<int, int> get snakes => _layout.snakes;
  Map<int, int> get ladders => _layout.ladders;

  /// True while a roll is animating (dice + step-by-step walk). Blocks a new
  /// roll and lets the screen disable the die until the move finishes.
  bool isMoving = false;

  /// The seat whose token is walking, climbing or sliding right now; null
  /// when every token is at rest. The board keeps this token out of its
  /// square's fan until it lands.
  String? movingId;

  /// Timings for the animated move (mutable so tests can zero them out).
  /// [diceSettle] covers the die's toss (it shows the result from ~560 ms);
  /// [stepDelay] is one skip to the next square, with no rest between skips.
  Duration diceSettle = const Duration(milliseconds: 800);
  Duration stepDelay = const Duration(milliseconds: 130);

  /// How long a ladder's "zip" and a snake's "swallow" take (F19): the turn
  /// waits this long while the board plays them. Zero makes a jump instant.
  Duration ladderClimb = const Duration(milliseconds: 710);
  Duration snakeSlide = const Duration(milliseconds: 1150);

  /// How long to hold on the settled die before passing the turn when the roll
  /// produced **no move** (overshoot near 100, or still stuck in the start
  /// house without a 1). Without this the turn switches ~immediately after the
  /// die settles, so the player never sees what they rolled. A normal move
  /// gets this "reading time" for free from the step-by-step walk.
  Duration noMoveLinger = const Duration(milliseconds: 900);

  /// Fire-once signals (roll, each step, snake, ladder, place, win) for the
  /// audio and haptics layer. Broadcast so a screen can listen without the game tracking who's
  /// attached.
  final StreamController<GameEvent> _events =
      StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  SnakeLadderGame(List<Player> players,
      {Dice? dice, BoardLayout? layout, Random? rng})
      : dice = dice ?? Dice(),
        _rng = rng ?? Random(),
        _fixedLayout = layout,
        _layout = layout ?? BoardLayout.random(rng ?? Random()),
        turnManager = TurnManager(players),
        positions = {for (final p in players) p.id: 0};

  /// Rolls the die, then animates the token **one square at a time** and
  /// resolves snakes/ladders. Async so the UI can show the dice roll first and
  /// the walk stays legible instead of teleporting to the result.
  ///
  /// Ludo-style entry (confirmed 2026-07-12): a player waits in the start house
  /// (position 0) until they roll a **1** — the mirror of Ludo's roll-a-6-to-
  /// leave-the-yard. Rolling a 1 also grants an extra turn.
  /// True when [rollAndMove] would be accepted right now.
  bool get canRoll => winnerId == null && !isMoving;

  /// [forceRoll] replays a roll decided elsewhere (online play: the host's real
  /// die) instead of rolling this device's own [dice].
  Future<void> rollAndMove({int? forceRoll}) async {
    if (!canRoll) return;
    isMoving = true;

    lastRoll = forceRoll ?? dice.roll();
    _events.add(GameEvent.diceRoll);
    notifyListeners(); // reveal the roll
    await Future<void>.delayed(diceSettle); // let the dice animation play out

    final player = turnManager.currentPlayer;
    final start = positions[player.id]!;

    // Did the token actually advance this roll? A no-move roll (stuck in the
    // start house, or an overshoot near 100) skips the step-by-step walk, so we
    // hold on the settled die below before passing the turn.
    var moved = false;

    if (start == 0) {
      // In the start house: only a 1 puts you on the board (→ square 1).
      if (lastRoll == 1) {
        positions[player.id] = 1;
        moved = true;
        movingId = player.id;
        _events.add(GameEvent.tokenOut);
        notifyListeners();
        await Future<void>.delayed(stepDelay);
        await _resolveSnakeOrLadder(player.id, 1);
      }
    } else {
      final landing = start + lastRoll;
      if (landing <= boardSize) {
        // Walk one square at a time.
        movingId = player.id;
        for (var pos = start + 1; pos <= landing; pos++) {
          positions[player.id] = pos;
          _events.add(GameEvent.step);
          notifyListeners();
          await Future<void>.delayed(stepDelay);
        }
        moved = true;
        await _resolveSnakeOrLadder(player.id, landing);
      }
      // landing > boardSize → overshoot, no move (must land exactly on 100).
    }

    // Overshoot / still-in-house rolls move nothing, so let the die linger long
    // enough to read before the turn flips to the next player.
    if (!moved) {
      await Future<void>.delayed(noMoveLinger);
    }

    final finalPos = positions[player.id]!;
    if (finalPos == boardSize) {
      finishOrder.add(player.id);
      final left = players.where((p) => !isOut(p.id)).length;
      if (left <= 1) {
        // Only one (or nobody) left to play: the match is over.
        winnerId = finishOrder.first;
        _events.add(GameEvent.win);
      } else {
        // A place, and the rest play on. A finishing 1's extra roll is
        // dropped: the turn passes.
        _events.add(GameEvent.placed);
        _nextTurn();
      }
    } else if (lastRoll != 1) {
      // A 1 grants an extra turn (like a 6 in Ludo); anything else ends it.
      _nextTurn();
    }

    movingId = null;
    isMoving = false;
    notifyListeners();
  }

  /// Pass the turn to the next seat still playing (not finished, not
  /// left). The die goes blank for them (as in Ludo), so nobody starts on
  /// the last player's number.
  void _nextTurn() {
    lastRoll = 0;
    for (var i = 0; i < players.length; i++) {
      turnManager.nextTurn();
      if (!isOut(turnManager.currentPlayer.id)) return;
    }
  }

  /// Remove [playerId] from the match (online, F15: their device was away
  /// too long). Their piece leaves the board, the turn order skips them, and
  /// if they held the turn it passes on. A player who has finished keeps
  /// their place and can't leave. When only one player is left playing the
  /// match ends: the first finisher wins, or that last player if nobody has
  /// finished.
  ///
  /// Only call it between moves (`canRoll`), as `MatchSync` does.
  void forfeit(String playerId) {
    if (winnerId != null ||
        isOut(playerId) ||
        !positions.containsKey(playerId)) {
      return;
    }
    forfeited.add(playerId);
    final left = [
      for (final p in players)
        if (!isOut(p.id)) p
    ];
    if (left.length <= 1) {
      winnerId = finishOrder.isNotEmpty
          ? finishOrder.first
          : left.isNotEmpty
              ? left.first.id
              : playerId; // unreachable: a match always has 2+ seats
      _events.add(GameEvent.win);
    } else if (turnManager.currentPlayer.id == playerId) {
      _nextTurn();
    }
    notifyListeners();
  }

  /// If [square] holds a snake head or ladder foot, jump the token to the far
  /// end and emit the matching event. The board plays the climb or the slide
  /// over [ladderClimb] / [snakeSlide], and the turn waits for it to finish.
  Future<void> _resolveSnakeOrLadder(String playerId, int square) async {
    final dest = snakes[square] ?? ladders[square];
    if (dest == null) return;
    final isSnake = snakes.containsKey(square);
    positions[playerId] = dest;
    _events.add(isSnake ? GameEvent.snakeBite : GameEvent.ladderClimb);
    notifyListeners();
    await Future<void>.delayed(isSnake ? snakeSlide : ladderClimb);
  }

  /// Restart with the same players: everyone back to the start, first player
  /// to move, no winner, and a **fresh randomised board** (unless a fixed
  /// layout was supplied). Used by "Rematch" on the results screen.
  void reset() {
    for (final id in positions.keys) {
      positions[id] = 0;
    }
    lastRoll = 0;
    winnerId = null;
    finishOrder.clear();
    forfeited.clear();
    isMoving = false;
    movingId = null;
    turnManager.reset();
    _layout = _fixedLayout ?? BoardLayout.random(_rng);
    notifyListeners();
  }

  List<Player> get players => turnManager.players;

  // --- Persistence ---------------------------------------------------------

  /// Serialize the resumable state — including the per-match [_layout] so the
  /// SAME board (its snakes and ladders) comes back on resume. Transient
  /// `isMoving` and animation timings are omitted (restored to their defaults).
  Map<String, dynamic> toJson() => {
        'positions': positions,
        'lastRoll': lastRoll,
        'winnerId': winnerId,
        'finishOrder': finishOrder,
        'currentIndex': turnManager.currentIndex,
        'forfeited': forfeited,
        'layout': _layout.toJson(),
      };

  /// Rebuild a game from [toJson] output. The saved layout is restored into a
  /// mutable `_layout` (NOT `_fixedLayout`), so a later Rematch still gets a
  /// fresh random board.
  factory SnakeLadderGame.fromJson(
      List<Player> players, Map<String, dynamic> json,
      {Dice? dice}) {
    final game = SnakeLadderGame(players, dice: dice);
    final saved = (json['positions'] as Map?)?.cast<String, dynamic>() ?? {};
    saved.forEach((id, value) {
      if (game.positions.containsKey(id)) game.positions[id] = value as int;
    });
    game.lastRoll = json['lastRoll'] as int? ?? 0;
    game.winnerId = json['winnerId'] as String?;
    game.turnManager.restoreIndex(json['currentIndex'] as int? ?? 0);
    for (final id in (json['forfeited'] as List?) ?? const []) {
      if (id is String &&
          game.positions.containsKey(id) &&
          !game.forfeited.contains(id)) {
        game.forfeited.add(id);
      }
    }
    for (final id in (json['finishOrder'] as List?) ?? const []) {
      if (id is String &&
          game.positions.containsKey(id) &&
          !game.finishOrder.contains(id) &&
          !game.forfeited.contains(id)) {
        game.finishOrder.add(id);
      }
    }
    // A save from before places: its winner was the one finisher.
    if (game.finishOrder.isEmpty && game.winnerId != null) {
      game.finishOrder.add(game.winnerId!);
    }
    final layout = json['layout'];
    if (layout is Map) {
      game._layout = BoardLayout.fromJson(layout.cast<String, dynamic>());
    }
    return game;
  }

  SavedGameEnvelope toEnvelope() => SavedGameEnvelope(
        gameType: GameStorage.snakeLadder,
        players: players,
        game: toJson(),
      );

  @override
  void dispose() {
    _events.close();
    super.dispose();
  }
}
