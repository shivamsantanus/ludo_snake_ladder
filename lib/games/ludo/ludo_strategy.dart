import 'ludo_models.dart';

/// Chooses which of the [movable] tokens to play for a given [roll], by a fixed
/// priority ladder. Used both when a **bot** takes its turn and when a **human**
/// lets the "choose a token" prompt time out (idle auto-move) — the same
/// sensible move in either case.
///
/// Priority (highest first):
///   1. **Capture** an opponent — landing on an opponent's token on a non-safe
///      cell sends it back to its yard. Among captures, prefer the one that
///      sends back the *most-advanced* victim (the biggest setback).
///   2. **Release** a token from the yard — only possible on a 6; getting a new
///      piece into play is worth more than nudging one already out.
///   3. **Reach safety or home** — a move that lands the token on a **safe star
///      cell** (where it can't be captured) OR carries it into its home stretch
///      / all the way home. Ranked by how far the landing is: home progress
///      (past the shared loop) naturally outranks a plain safe-cell landing, and
///      the furthest-along token wins within each.
///   4. **Advance** — otherwise move a token already on the board, preferring one
///      that is currently *exposed* (not sheltered on a safe cell — it's already
///      at risk, so make progress with it) and, failing that, the furthest along.
///
/// [movable] must be non-empty and contain only legal moves for [roll] (i.e. the
/// list `LudoGame` already computes: yard tokens only when [roll] is 6, on-board
/// tokens only when they don't overshoot the finish). [opponentTokens] is every
/// token NOT owned by the player to move, used to detect captures.
LudoToken chooseLudoToken({
  required List<LudoToken> movable,
  required int roll,
  required Iterable<LudoToken> opponentTokens,
}) {
  assert(movable.isNotEmpty, 'chooseLudoToken needs at least one movable token');
  final opponents = opponentTokens.toList(growable: false);

  // 1. Capture — prefer the move that sends back the most-advanced victim.
  LudoToken? bestCapture;
  var bestVictimSteps = -1;
  for (final t in movable) {
    final victim = _captureVictim(t, roll, opponents);
    if (victim != null && victim.steps > bestVictimSteps) {
      bestVictimSteps = victim.steps;
      bestCapture = t;
    }
  }
  if (bestCapture != null) return bestCapture;

  // 2. Release a token from the yard (a 6 was rolled).
  final fromYard = movable.where((t) => t.isInYard).toList();
  if (fromYard.isNotEmpty) return fromYard.first;

  // 3. Reach safety or home — land on a safe star cell, or move into the home
  //    stretch / home. Sorted by landing distance, so home progress (steps >=
  //    52) outranks a safe-cell landing (steps <= 51), furthest-along first.
  final safeOrHome = movable.where((t) {
    if (t.isInYard) return false;
    if (_landingSteps(t, roll) >= sharedPathLength) return true; // into home
    final landing = _landingSharedIndex(t, roll);
    return landing != null && safeCells.contains(landing); // onto a safe star
  }).toList();
  if (safeOrHome.isNotEmpty) {
    safeOrHome
        .sort((a, b) => _landingSteps(b, roll).compareTo(_landingSteps(a, roll)));
    return safeOrHome.first;
  }

  // 4. Advance a token already on the board: exposed first, then furthest along.
  final onBoard = movable.where((t) => !t.isInYard).toList();
  if (onBoard.isNotEmpty) {
    onBoard.sort((a, b) {
      final byExposure =
          _boolRank(_isExposed(b)).compareTo(_boolRank(_isExposed(a)));
      if (byExposure != 0) return byExposure;
      return b.steps.compareTo(a.steps);
    });
    return onBoard.first;
  }

  // Only yard tokens remain but none could be released (roll != 6) — this can't
  // happen given a valid [movable], but fall back safely rather than throw.
  return movable.first;
}

/// The opponent token this move would capture, or null if it captures nothing.
/// A capture requires landing on the shared path (not the home stretch) on a
/// cell that isn't safe and holds at least one opponent token.
LudoToken? _captureVictim(LudoToken token, int roll, List<LudoToken> opponents) {
  final landing = _landingSharedIndex(token, roll);
  if (landing == null || safeCells.contains(landing)) return null;
  LudoToken? victim;
  for (final o in opponents) {
    if (o.sharedIndex == landing && (victim == null || o.steps > victim.steps)) {
      victim = o;
    }
  }
  return victim;
}

/// The `steps` value [token] would have after moving [roll]. Yard tokens (only
/// legal to move on a 6) step onto their start cell (steps 1).
int _landingSteps(LudoToken token, int roll) =>
    token.isInYard ? 1 : token.steps + roll;

/// The shared-loop cell [token] would land on after [roll], or null if it lands
/// in the home stretch (steps >= 52) or stays in the yard.
int? _landingSharedIndex(LudoToken token, int roll) {
  final steps = _landingSteps(token, roll);
  if (steps < 1 || steps > sharedPathLength - 1) return null;
  return (token.color.startIndex + steps - 1) % sharedPathLength;
}

/// A token is "exposed" when it currently sits on a shared cell that isn't safe.
bool _isExposed(LudoToken token) {
  final idx = token.sharedIndex;
  return idx != null && !safeCells.contains(idx);
}

int _boolRank(bool value) => value ? 1 : 0;
