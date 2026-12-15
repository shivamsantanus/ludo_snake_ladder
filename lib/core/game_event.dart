/// Discrete signals a game emits so that presentation layers (audio, haptics,
/// confetti, …) can react to *the moment a thing happened* rather than polling
/// game state on every rebuild.
///
/// Game logic emits these; it never plays sounds itself. A single listener per
/// screen bridges a game's event stream to `AudioService` and
/// `HapticsService`, keeping the rules pure and testable and the sound mapping
/// in one place.
///
/// Two kinds (F3): the routine beats of every turn (a roll, each hop, a token
/// coming out or getting home, the bonus-roll burst) and the [turningPoint]s
/// (capture, snake, ladder, a place, the win). Adding one is a three-step
/// change: add a value here, emit it from the game, and map it to a clip in
/// `AudioService` and a buzz in `HapticsService`.
enum GameEvent {
  /// Either game: the die was rolled (fires as its toss starts).
  diceRoll,

  /// Either game: a token hopped one square (Ludo: each cell of a move;
  /// Snakes & Ladders: each square of the walk).
  step,

  /// A token came into play: Ludo, out of the yard on a 6; Snakes & Ladders,
  /// out of the start house onto square 1 on a 1.
  tokenOut,

  /// Ludo: a token reached the centre (its leap home).
  tokenHome,

  /// The die settled on the bonus face and its gold burst plays: Ludo's 6,
  /// Snakes & Ladders' 1. Cued by the screen when the die settles (the
  /// engine's own wait is a little longer than the toss), not by the engine.
  bonusRoll,

  /// Ludo: a token landed on an opponent and sent it back to its yard — the
  /// classic "faah!" kill.
  capture(turningPoint: true),

  /// Snakes & Ladders: landed on a snake's head and slid down.
  snakeBite(turningPoint: true),

  /// Snakes & Ladders: landed on a ladder's foot and climbed up.
  ladderClimb(turningPoint: true),

  /// Either game: someone just won.
  win(turningPoint: true),

  /// A player took a place (1st, 2nd, …) while the others play on: Ludo
  /// (F16) all 4 tokens home, Snakes & Ladders (F19) reached 100. The
  /// match-ending finish emits [win] instead.
  placed(turningPoint: true);

  const GameEvent({this.turningPoint = false});

  /// A dramatic moment (capture, snake, ladder, place, win), as opposed to a
  /// routine beat of every turn.
  final bool turningPoint;
}
