import 'models/player.dart';

/// Tracks whose turn it is. Shared by every board game module so turn order
/// logic isn't reimplemented per game.
class TurnManager {
  final List<Player> players;
  int _currentIndex = 0;

  TurnManager(this.players);

  Player get currentPlayer => players[_currentIndex];

  /// The current seat index — exposed so an in-progress game can be saved and
  /// restored (see [restoreIndex]).
  int get currentIndex => _currentIndex;

  void nextTurn() {
    _currentIndex = (_currentIndex + 1) % players.length;
  }

  /// Restore whose turn it is when resuming a saved game. Clamped to a valid
  /// seat so a corrupt save can't index out of range.
  void restoreIndex(int index) {
    if (players.isEmpty) return;
    _currentIndex = index % players.length;
  }

  /// Return to the first player (used when a game is restarted).
  void reset() {
    _currentIndex = 0;
  }
}
