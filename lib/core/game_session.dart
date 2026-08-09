/// Mediates who may act on THIS device — the seam every game screen talks
/// through instead of always assuming every seat is theirs to play.
///
/// Hotseat (today): one shared phone, so every seat is local and free to
/// act — see [LocalSession]. A future `NetworkSession` (online multiplayer)
/// only lets the seat matching [localPlayerId] act; every other seat's turn
/// is read-only here, because that seat's own device enforces itself the
/// same way. Introducing this seam now means later online support only has
/// to plug in a new [GameSession] implementation — the game screens
/// themselves don't change again.
abstract class GameSession {
  const GameSession();

  /// Null in hotseat: there's no single local identity, every seat is local.
  String? get localPlayerId;

  /// Whether the seat whose turn it currently is may act on this device.
  bool isMyTurn(String currentPlayerId) =>
      localPlayerId == null || localPlayerId == currentPlayerId;
}

/// The only [GameSession] today: everyone shares one phone, so every seat is
/// local and every turn may be played from this device.
class LocalSession extends GameSession {
  const LocalSession();

  @override
  String? get localPlayerId => null;
}
