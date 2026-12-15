/// Discrete "turning point" signals a game emits so that presentation layers
/// (audio, haptics, confetti, …) can react to *the moment a thing happened*
/// rather than polling game state on every rebuild.
///
/// Game logic emits these; it never plays sounds itself. A single listener per
/// screen bridges a game's event stream to [AudioService], keeping the rules
/// pure and testable and the audio mapping in one place.
///
/// Scope for now: the dramatic key moments only. Adding a new turning point is
/// a two-step change — add a value here, emit it from the game, and map it to a
/// clip in [AudioService] (no widget changes needed).
enum GameEvent {
  /// Ludo: a token landed on an opponent and sent it back to its yard — the
  /// classic "faah!" kill.
  capture,

  /// Snakes & Ladders: landed on a snake's head and slid down.
  snakeBite,

  /// Snakes & Ladders: landed on a ladder's foot and climbed up.
  ladderClimb,

  /// Either game: someone just won.
  win,

  /// A player took a place (1st, 2nd, …) while the others play on: Ludo
  /// (F16) all 4 tokens home, Snakes & Ladders (F19) reached 100. The
  /// match-ending finish emits [win] instead.
  placed,
}
