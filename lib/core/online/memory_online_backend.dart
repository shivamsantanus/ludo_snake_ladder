import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'match_action.dart';
import 'online_backend.dart';
import 'room.dart';

/// An [OnlineBackend] that keeps every room in memory, in this process.
///
/// It is a real implementation of the whole lobby contract — create, join,
/// bots, colours, start, leave, live updates — just with no network under it.
/// Two purposes:
///
/// 1. **Tests.** The lobby UI and room rules are exercised without Firebase,
///    a device, or a connection.
/// 2. **The lobby preview.** Until `flutterfire configure` has been run this
///    is what the app's lobby runs against, so the flow can be walked through
///    and critiqued on a device. [isNetworked] is false, and the lobby shows a
///    prominent notice, so a preview can never be mistaken for real online
///    play — two phones running this backend cannot see each other.
class MemoryOnlineBackend implements OnlineBackend {
  final Random _random;
  final Map<String, Room> _rooms = {};
  final Map<String, StreamController<Room?>> _watchers = {};

  String? _uid;
  int _uidCounter = 0;

  MemoryOnlineBackend({Random? random}) : _random = random ?? Random();

  @override
  bool get isNetworked => false;

  @override
  String? get currentUid => _uid;

  @override
  Future<String> signIn() async => _uid ??= 'device-${++_uidCounter}';

  /// Pretend this process is a different device, so ONE backend instance can
  /// stand in for two players in a test (create as device A, then join as
  /// device B against the same in-memory rooms).
  @visibleForTesting
  void debugSignInAs(String uid) => _uid = uid;

  String _requireUid() {
    final uid = _uid;
    if (uid == null) {
      throw const OnlineException('Not signed in yet.');
    }
    return uid;
  }

  Room _requireRoom(String code) {
    final room = _rooms[RoomCode.normalize(code)];
    if (room == null) {
      throw const OnlineException("That room code doesn't exist.");
    }
    return room;
  }

  Room _requireHost(String code) {
    final room = _requireRoom(code);
    if (!room.isHost(_requireUid())) {
      throw const OnlineException('Only the host can change the room.');
    }
    return room;
  }

  /// Commit [room] and push it to everyone watching.
  Room _commit(Room room) {
    _rooms[room.code] = room;
    _watchers[room.code]?.add(room);
    return room;
  }

  @override
  Future<Room> createRoom({
    required String gameType,
    required String hostName,
  }) async {
    final uid = _requireUid();
    final code = _freshCode();
    final room = Room(
      code: code,
      gameType: gameType,
      hostUid: uid,
      status: RoomStatus.waiting,
      seats: const [],
    ).withSeat(name: hostName, occupantUid: uid)!;
    return _commit(room);
  }

  String _freshCode() {
    // Codes are short enough to collide eventually; retry rather than hand two
    // groups the same room.
    for (var attempt = 0; attempt < 50; attempt++) {
      final code = RoomCode.generate(_random);
      if (!_rooms.containsKey(code)) return code;
    }
    throw const OnlineException('Could not create a room. Try again.');
  }

  @override
  Future<Room> joinRoom({required String code, required String name}) async {
    final uid = _requireUid();
    final room = _requireRoom(code);
    // Re-joining your own room is a no-op rather than an error — a reconnect
    // shouldn't cost you your seat, even mid-match.
    if (room.seatOf(uid) != null) return room;
    if (room.status != RoomStatus.waiting) {
      throw const OnlineException('That match has already started.');
    }
    final joined = room.withSeat(name: name, occupantUid: uid);
    if (joined == null) {
      throw const OnlineException('That room is full.');
    }
    return _commit(joined);
  }

  @override
  Future<Room> addBot(String code) async {
    final room = _requireHost(code);
    final withBot = room.withSeat(
      name: 'Bot ${room.seats.length + 1}',
      isBot: true,
    );
    if (withBot == null) {
      throw const OnlineException('The room is full.');
    }
    return _commit(withBot);
  }

  @override
  Future<Room> removeSeat(String code, int seatIndex) async {
    final room = _requireHost(code);
    if (seatIndex == 0) {
      throw const OnlineException("The host's seat can't be removed.");
    }
    return _commit(room.withoutSeat(seatIndex));
  }

  @override
  Future<Room> setSeatColor(String code, int seatIndex, int colorValue) async {
    final room = _requireRoom(code);
    final uid = _requireUid();
    final seat = room.seatOf(uid);
    // Your own colour is yours; the host may also restyle bot seats.
    final mayChange = room.isHost(uid) || seat?.index == seatIndex;
    if (!mayChange) {
      throw const OnlineException("You can only change your own colour.");
    }
    return _commit(room.withSeatColor(seatIndex, colorValue));
  }

  @override
  Future<Room> startMatch(String code) async {
    final room = _requireHost(code);
    if (!room.canStart) {
      throw const OnlineException('You need at least two players to start.');
    }
    return _commit(room.started(_random.nextInt(Room.maxSeed)));
  }

  // --- In-match traffic ------------------------------------------------------

  final Map<String, List<MatchAction>> _actions = {};
  final Map<String, StreamController<MatchAction>> _actionFeeds = {};
  final Map<String, List<MatchIntent>> _intents = {};
  final Map<String, StreamController<MatchIntent>> _intentFeeds = {};

  // Identity is NOT checked on match traffic here: this one process stands in
  // for several devices via [debugSignInAs], so "who is signed in" is just
  // whoever switched last. The Firebase rules enforce host-only publishing
  // and own-uid intents; `MatchSync` re-checks seat ownership on the host.

  @override
  Future<void> publishAction(String code, MatchAction action) async {
    final room = _requireRoom(code);
    final log = _actions.putIfAbsent(room.code, () => []);
    if (action.seq != log.length) {
      throw const OnlineException('That move is out of order.');
    }
    log.add(action);
    _actionFeeds[room.code]?.add(action);
  }

  @override
  Stream<MatchAction> watchActions(String code) {
    final normalized = RoomCode.normalize(code);
    return _replayThenLive(
      () => List.of(_actions[normalized] ?? const <MatchAction>[]),
      _actionFeeds.putIfAbsent(
          normalized, () => StreamController<MatchAction>.broadcast()),
    );
  }

  @override
  Future<void> sendIntent(String code, MatchIntent intent) async {
    final room = _requireRoom(code);
    _intents.putIfAbsent(room.code, () => []).add(intent);
    _intentFeeds[room.code]?.add(intent);
  }

  @override
  Stream<MatchIntent> watchIntents(String code) {
    final normalized = RoomCode.normalize(code);
    return _replayThenLive(
      () => List.of(_intents[normalized] ?? const <MatchIntent>[]),
      _intentFeeds.putIfAbsent(
          normalized, () => StreamController<MatchIntent>.broadcast()),
    );
  }

  @override
  Future<int> actionCount(String code) async =>
      _actions[RoomCode.normalize(code)]?.length ?? 0;

  final Map<String, StreamController<MatchEmote>> _emoteFeeds = {};

  @override
  Future<void> sendEmote(String code, MatchEmote emote) async {
    final room = _requireRoom(code);
    _emoteFeeds[room.code]?.add(emote);
  }

  @override
  Stream<MatchEmote> watchEmotes(String code) => _emoteFeeds
      .putIfAbsent(RoomCode.normalize(code),
          () => StreamController<MatchEmote>.broadcast())
      .stream;

  final Map<String, Set<String>> _present = {};
  final Map<String, StreamController<Set<String>>> _presenceFeeds = {};

  @override
  Future<void> setPresence(String code, String uid,
      {required bool online}) async {
    final normalized = RoomCode.normalize(code);
    final set = _present.putIfAbsent(normalized, () => {});
    final changed = online ? set.add(uid) : set.remove(uid);
    if (changed) _presenceFeeds[normalized]?.add(Set.of(set));
  }

  @override
  Stream<Set<String>> watchPresence(String code) {
    final normalized = RoomCode.normalize(code);
    final feed = _presenceFeeds.putIfAbsent(
        normalized, () => StreamController<Set<String>>.broadcast());
    return Stream<Set<String>>.multi((listener) {
      listener.add(Set.of(_present[normalized] ?? const <String>{}));
      final sub = feed.stream.listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  /// Same "seed, then live updates" shape as [watchRoom], for a log.
  Stream<T> _replayThenLive<T>(
    List<T> Function() existing,
    StreamController<T> feed,
  ) {
    return Stream<T>.multi((listener) {
      existing().forEach(listener.add);
      final sub = feed.stream.listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> finishMatch(String code) async {
    final uid = _requireUid();
    final room = _requireRoom(code);
    if (!room.isHost(uid) || room.status != RoomStatus.inProgress) return;
    _commit(room.withStatus(RoomStatus.finished));
  }

  @override
  Future<Room> rematch(String code, {String? winner}) async {
    final uid = _requireUid();
    final room = _requireRoom(code);
    if (!room.isHost(uid)) {
      throw const OnlineException('Only the host can start a rematch.');
    }
    // The old log goes first, as on Firebase.
    _actions.remove(room.code);
    _intents.remove(room.code);
    final next = room.rematched(winner: winner);
    _commit(next);
    return next;
  }

  @override
  Future<void> leaveRoom(String code) async {
    final uid = _requireUid();
    final normalized = RoomCode.normalize(code);
    final room = _rooms[normalized];
    if (room == null) return;
    if (room.isHost(uid)) {
      // No host, no room — everyone else is told it ended (null).
      _rooms.remove(normalized);
      _watchers[normalized]?.add(null);
      return;
    }
    // Mid-match a guest keeps its seat — see OnlineBackend.leaveRoom. Once
    // the match is over (finished) or not begun (waiting), it's freed.
    if (room.status == RoomStatus.inProgress) return;
    final seat = room.seatOf(uid);
    if (seat == null) return;
    _commit(room.withoutSeat(seat.index));
  }

  @override
  Stream<Room?> watchRoom(String code) {
    final normalized = RoomCode.normalize(code);
    final controller = _watchers.putIfAbsent(
      normalized,
      () => StreamController<Room?>.broadcast(),
    );
    // Replay the current value so a late listener isn't blank until the next
    // change — the same "seed, then live updates" shape a real backend gives
    // you. `Stream.multi` lets the seed be delivered synchronously on listen
    // and the subscription attached immediately after, with no suspension
    // point between them where an update could slip through unseen.
    return Stream<Room?>.multi((listener) {
      listener.add(_rooms[normalized]);
      final sub = controller.stream.listen(
        listener.add,
        onError: listener.addError,
      );
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> dispose() async {
    for (final c in _watchers.values) {
      await c.close();
    }
    _watchers.clear();
    _rooms.clear();
    for (final c in [..._actionFeeds.values, ..._intentFeeds.values]) {
      await c.close();
    }
    for (final c in _presenceFeeds.values) {
      await c.close();
    }
    _presenceFeeds.clear();
    _present.clear();
    _actionFeeds.clear();
    _intentFeeds.clear();
    _actions.clear();
    _intents.clear();
  }
}
