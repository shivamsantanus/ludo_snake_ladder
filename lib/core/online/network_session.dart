import '../game_session.dart';
import 'room.dart';

/// The online counterpart to `LocalSession`: this device owns exactly ONE
/// seat, so every other seat's turn is read-only here (that player's own
/// device drives it).
///
/// **Bot seats belong to the host.** A bot has no device of its own, so
/// somebody has to roll for it — and if every device did, four phones would
/// each resolve the same bot turn. The host is already the authoritative
/// engine owner under host-authoritative play, so it resolves bot seats too
/// and broadcasts the result like any other action. That's why [isMyTurn]
/// returns true for a bot seat only on the host.
///
/// [localPlayerId] is non-nullable here, deliberately narrowing the base
/// class's nullable getter: null means "every seat is local" (hotseat), which
/// would hand a remote player control of the whole board.
class NetworkSession extends GameSession {
  @override
  final String localPlayerId;

  /// Whether this device created the room, and therefore owns the real engine
  /// and resolves bot seats.
  final bool isHost;

  /// Seats the computer plays, as engine player ids ('p0'..'p3').
  final Set<String> botPlayerIds;

  const NetworkSession({
    required this.localPlayerId,
    required this.isHost,
    this.botPlayerIds = const {},
  });

  /// Build the session for [uid]'s device from the shared room state.
  /// Returns null if that device holds no seat (it isn't playing this match).
  static NetworkSession? forUid(Room room, String uid) {
    final seat = room.seatOf(uid);
    if (seat == null) return null;
    return NetworkSession(
      localPlayerId: seat.playerId,
      isHost: room.isHost(uid),
      botPlayerIds: room.botPlayerIds,
    );
  }

  @override
  bool isMyTurn(String currentPlayerId) =>
      currentPlayerId == localPlayerId ||
      (isHost && botPlayerIds.contains(currentPlayerId));
}
