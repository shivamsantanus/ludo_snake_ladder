import 'match_action.dart';
import 'room.dart';

/// Something went wrong creating or joining a room. Carries a
/// player-readable [message] — the lobby surfaces it directly, so keep the
/// wording user-facing rather than technical.
class OnlineException implements Exception {
  final String message;

  /// Technical cause (error code, which step timed out). Never shown in a
  /// release build — test builds show it in the lobby's connection check, so
  /// a tester can screenshot the real reason without USB debugging.
  final String? detail;

  const OnlineException(this.message, {this.detail});

  OnlineException withDetail(String detail) =>
      OnlineException(message, detail: detail);

  /// The device signed in but can't get an answer from the game server — most
  /// often a network that blocks or can't resolve the database host.
  static const unreachable = OnlineException(
    "Can't reach the game server. Check your internet connection, or try "
    'switching between Wi-Fi and mobile data.',
  );

  /// Fallback for an error nothing translated.
  static const unexpected =
      OnlineException('Something went wrong talking to the game server. '
          'Try again.');

  @override
  String toString() =>
      'OnlineException: $message${detail == null ? '' : ' ($detail)'}';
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
  /// unknown, the room is full, or the match has already started — unless
  /// this device already holds a seat, in which case it's a rejoin and the
  /// room comes back as-is (in progress or not).
  Future<Room> joinRoom({required String code, required String name});

  /// Host only: add a computer seat to fill the table.
  Future<Room> addBot(String code);

  /// Host only: remove a seat (a bot, or a player being dropped).
  Future<Room> removeSeat(String code, int seatIndex);

  /// Change a seat's colour (your own; the host may also set a bot's). Other
  /// seats keep theirs, so two may hold the same colour (F18).
  Future<Room> setSeatColor(String code, int seatIndex, int colorValue);

  /// Host only: flip the room to [RoomStatus.inProgress] and fix its
  /// [Room.matchSeed].
  Future<Room> startMatch(String code);

  /// Host only: the match on the board has a result. Flips the room to
  /// [RoomStatus.finished], so a guest leaving now gives up its seat rather
  /// than keeping it for a match that's over (F5). No-op if already finished.
  Future<void> finishMatch(String code);

  /// Host only: a rematch in the same room (F5). Drops the old match log and
  /// intents FIRST, then puts the room back to [RoomStatus.waiting] with
  /// [Room.round] + 1 and [winner] as [Room.lastWinner]. Every match screen
  /// sees the new round and goes back to the room, where the host can change
  /// bots and everyone their colour before starting again.
  Future<Room> rematch(String code, {String? winner});

  // --- In-match traffic (Phase C) -------------------------------------------
  //
  // Kept apart from the room object on purpose: room edits rewrite the whole
  // room, which would wipe anything nested under it.

  /// Host only: append [action] to the match log. Fails if that [MatchAction.seq]
  /// is already taken — the log is append-only and gap-free.
  Future<void> publishAction(String code, MatchAction action);

  /// Every action in the match log, oldest first: the existing ones on listen,
  /// then each new one as it lands.
  Stream<MatchAction> watchActions(String code);

  /// A guest asks the host to play its turn.
  Future<void> sendIntent(String code, MatchIntent intent);

  /// The host's inbox of guest intents: existing ones on listen, then live.
  Stream<MatchIntent> watchIntents(String code);

  /// How many actions the log holds right now — the point a (re)joining
  /// device fast-forwards to before it starts animating.
  Future<int> actionCount(String code);

  // --- Emotes (F5) -----------------------------------------------------------

  /// Send a quick emote to everyone in the match (this device included).
  Future<void> sendEmote(String code, MatchEmote emote);

  /// Emotes sent from now on. Unlike the move log, older ones are NOT
  /// replayed: an emote from before this device opened the board is stale.
  Stream<MatchEmote> watchEmotes(String code);

  // --- Presence (Phase D) ----------------------------------------------------

  /// Mark device [uid] as in (or out of) the match. The Firebase version also
  /// arranges for the mark to vanish on its own if the connection drops, so a
  /// killed app or a dead network counts as "away" without anyone saying so.
  Future<void> setPresence(String code, String uid, {required bool online});

  /// The uids currently in the match, re-emitted on every change.
  Stream<Set<String>> watchPresence(String code);

  /// Give up this device's seat. If the host leaves, the room closes. While a
  /// match is in progress a guest KEEPS its seat (seats map to engine player
  /// ids, so removing one would reshuffle everyone mid-game) — leaving just
  /// means going away, which presence reports and the host covers for.
  Future<void> leaveRoom(String code);

  /// Live view of a room. Emits null when the room no longer exists (host left
  /// or it was closed), which the lobby treats as "the room ended".
  Stream<Room?> watchRoom(String code);

  Future<void> dispose();
}
