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
/// ignored (you must land exactly on 100 to win). The board is randomised per
/// match.
class SnakeLadderGame extends ChangeNotifier {
  final TurnManager turnManager;
  final Dice dice;
  final Map<String, int> positions;
  int lastRoll = 0;
  String? winnerId;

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

  /// Timings for the animated move (mutable so tests can zero them out).
  Duration diceSettle = const Duration(milliseconds: 650);
  Duration stepDelay = const Duration(milliseconds: 240);

  /// Animation duration the board should use for the token's CURRENT move. A
  /// single-cell walk step uses the quick [_hop]; a snake/ladder jump sets this
  /// to a span-proportional value (see [_slideDuration]) so a long chute
  /// visibly takes longer to traverse than a short one. The board view reads it
  /// for its AnimatedPositioned duration.
  Duration tokenAnimDuration = _hop;
  static const Duration _hop = Duration(milliseconds: 170);

  /// Per-square slide time for a snake/ladder jump, clamped so a tiny chute
  /// still reads and a huge one doesn't drag. Mutable so tests can zero them —
  /// set [slidePerCell] to zero to make jumps instant.
  Duration slidePerCell = const Duration(milliseconds: 20);
  Duration minSlide = const Duration(milliseconds: 260);
  Duration maxSlide = const Duration(milliseconds: 900);

  /// How long to animate a jump sliding/climbing between board squares
  /// [from]→[to], scaled by the chute's span so size reads on screen.
  Duration _slideDuration(int from, int to) {
    if (slidePerCell == Duration.zero) return Duration.zero;
    final span = (from - to).abs();
    final ms = (span * slidePerCell.inMilliseconds)
        .clamp(minSlide.inMilliseconds, maxSlide.inMilliseconds);
    return Duration(milliseconds: ms);
  }

  /// How long to hold on the settled die before passing the turn when the roll
  /// produced **no move** (overshoot near 100, or still stuck in the start
  /// house without a 1). Without this the turn switches ~immediately after the
  /// die settles, so the player never sees what they rolled. A normal move
  /// gets this "reading time" for free from the step-by-step walk.
  Duration noMoveLinger = const Duration(milliseconds: 900);

  /// Fire-once "turning point" signals (snake, ladder, win) for the audio
  /// layer. Broadcast so a screen can listen without the game tracking who's
  /// attached.
  final StreamController<GameEvent> _events =
      StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  SnakeLadderGame(List<Player> players, {Dice? dice, BoardLayout? layout, Random? rng})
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
        notifyListeners();
        await Future<void>.delayed(stepDelay);
        await _resolveSnakeOrLadder(player.id, 1);
      }
    } else {
      final landing = start + lastRoll;
      if (landing <= boardSize) {
        // Walk one square at a time.
        for (var pos = start + 1; pos <= landing; pos++) {
          positions[player.id] = pos;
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
      winnerId = player.id;
      _events.add(GameEvent.win);
    } else if (lastRoll != 1) {
      // A 1 grants an extra turn (like a 6 in Ludo); anything else ends it.
      _nextTurn();
    }

    isMoving = false;
    notifyListeners();
  }

  /// Pass the turn to the next seat still in the match.
  void _nextTurn() {
    for (var i = 0; i < players.length; i++) {
      turnManager.nextTurn();
      if (!hasLeft(turnManager.currentPlayer.id)) return;
    }
  }

  /// Remove [playerId] from the match (online, F15: their device was away
  /// too long). Their piece leaves the board, the turn order skips them, and
  /// if they held the turn it passes on. When one player is left, they win.
  ///
  /// Only call it between moves (`canRoll`), as `MatchSync` does.
  void forfeit(String playerId) {
    if (winnerId != null ||
        hasLeft(playerId) ||
        !positions.containsKey(playerId)) {
      return;
    }
    forfeited.add(playerId);
    final left = [for (final p in players) if (!hasLeft(p.id)) p];
    if (left.length <= 1) {
      winnerId = left.isNotEmpty ? left.first.id : playerId;
      _events.add(GameEvent.win);
    } else if (turnManager.currentPlayer.id == playerId) {
      _nextTurn();
    }
    notifyListeners();
  }

  /// If [square] holds a snake head or ladder foot, jump the token to the far
  /// end and emit the matching event. The slide/climb animates over a
  /// span-proportional duration (see [_slideDuration]) so a big chute takes
  /// longer to traverse than a small one, and the turn waits for it to finish.
  Future<void> _resolveSnakeOrLadder(String playerId, int square) async {
    final dest = snakes[square] ?? ladders[square];
    if (dest == null) return;
    final isSnake = snakes.containsKey(square);
    positions[playerId] = dest;
    tokenAnimDuration = _slideDuration(square, dest);
    _events.add(isSnake ? GameEvent.snakeBite : GameEvent.ladderClimb);
    notifyListeners();
    await Future<void>.delayed(tokenAnimDuration);
    tokenAnimDuration = _hop;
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
    forfeited.clear();
    isMoving = false;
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
