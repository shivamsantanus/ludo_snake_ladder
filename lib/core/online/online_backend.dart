import 'room.dart';

/// Something went wrong creating or joining a room. Carries a
/// player-readable [message] — the lobby surfaces it directly, so keep the
/// wording user-facing rather than technical.
class OnlineException implements Exception {
  final String message;

  const OnlineException(this.message);

  @override
  String toString() => 'OnlineException: $message';
}

/// The room/lobby backend, kept behind an interface so the lobby UI and every
/// test can run without a live network.
///
/// Two implementations: [MemoryOnlineBackend] (in-memory — what tests use, and
/// what the lobby runs against until Firebase is configured) and a Firebase
/// Realtime Database implementation, which is the remaining half of Phase B
/// (see `ONLINE_MULTIPLAYER.md`). Because every mutator returns the resulting
/// [Room], the Firebase version can validate a proposed next-state server-side
/// before committing — which is what host-authoritative play needs.
abstract class OnlineBackend {
  /// True when this backend actually reaches other devices. The lobby shows a
  /// "not connected yet" notice when false, so a local-only preview can never
  /// be mistaken for a real online match.
  bool get isNetworked;

  /// This device's stable identity, once [signIn] has run.
  String? get currentUid;

  /// Anonymous sign-in — no login wall. Returns this device's uid.
  Future<String> signIn();

  /// Create a room with the caller as host and its only seat.
  Future<Room> createRoom({
    required String gameType,
    required String hostName,
  });

  /// Claim a seat in an existing room. Throws [OnlineException] if the code is
  /// unknown, the room is full, or the match has already started.
  Future<Room> joinRoom({required String code, required String name});

  /// Host only: add a computer seat to fill the table.
  Future<Room> addBot(String code);

  /// Host only: remove a seat (a bot, or a player being dropped).
  Future<Room> removeSeat(String code, int seatIndex);

  /// Change a seat's colour. Swaps with whichever seat currently holds it.
  Future<Room> setSeatColor(String code, int seatIndex, int colorValue);

  /// Host only: flip the room to [RoomStatus.inProgress].
  Future<Room> startMatch(String code);

  /// Give up this device's seat. If the host leaves, the room closes.
  Future<void> leaveRoom(String code);

  /// Live view of a room. Emits null when the room no longer exists (host left
  /// or it was closed), which the lobby treats as "the room ended".
  Stream<Room?> watchRoom(String code);

  Future<void> dispose();
}
