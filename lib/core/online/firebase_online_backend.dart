import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import 'match_action.dart';
import 'online_backend.dart';
import 'room.dart';

/// The real [OnlineBackend]: rooms live in Firebase Realtime Database and
/// every device signs in anonymously (no login wall).
///
/// Rooms are stored at `/rooms/<CODE>` as [Room.toJson] — the same shape the
/// in-memory backend and the local save envelope already use, so this class is
/// mapping calls onto database refs rather than introducing a second model.
///
/// **Writes go through transactions.** Two people tapping "join" at the same
/// instant would otherwise both read a 3-seat room and both write a 4th seat,
/// losing one of them. A transaction re-reads and re-applies the change if the
/// room changed underneath, which is exactly the "validate a proposed
/// next-state" shape [Room]'s pure mutators were built for.
///
/// Client checks here are UX, not security — the database rules in
/// `database.rules.json` are the real enforcement (a modified client can call
/// anything it likes).
class FirebaseOnlineBackend implements OnlineBackend {
  final FirebaseAuth _auth;
  final FirebaseDatabase _db;
  final Random _random;

  FirebaseOnlineBackend({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
    Random? random,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = database ?? FirebaseDatabase.instance,
        _random = random ?? Random();

  @override
  bool get isNetworked => true;

  @override
  String? get currentUid => _auth.currentUser?.uid;

  DatabaseReference _ref(String code) =>
      _db.ref('rooms/${RoomCode.normalize(code)}');

  /// How long a room write may wait for the server before the player is told
  /// it can't be reached. Realtime Database queues writes indefinitely while
  /// offline, so without this a phone that can sign in (a Google host) but
  /// not reach the database host just spins forever.
  static const serverTimeout = Duration(seconds: 15);

  Future<T> _withTimeout<T>(Future<T> work, String step) => work.timeout(
        serverTimeout,
        onTimeout: () => throw OnlineException.unreachable.withDetail(
          'database: no answer to $step within ${serverTimeout.inSeconds}s',
        ),
      );

  /// Whether this device's live link to the database is open, straight from
  /// Firebase's `.info/connected`. Shown in the lobby's test-build connection
  /// check: signed in but never connected means the database host is
  /// unreachable from this phone, whatever the browser says.
  Stream<bool> get connected => _db
      .ref('.info/connected')
      .onValue
      .map((event) => event.snapshot.value == true);

  /// The sign-in in flight, shared. The lobby signs in when it opens AND again
  /// on Create/Join; before this, a tap during the first sign-in started a
  /// second one, minting a throwaway anonymous account each time.
  Future<String>? _signingIn;

  @override
  Future<String> signIn() {
    final existing = _auth.currentUser;
    if (existing != null) return Future.value(existing.uid);
    return _signingIn ??= _signIn()
        .timeout(
          serverTimeout,
          // A OnePlus Nord (Android 16) left the server holding a new account
          // per attempt while the app itself never finished signing in — and
          // with no limit here the Create button stayed disabled forever.
          onTimeout: () => throw OnlineException(
            "Sign-in didn't finish. Check your connection and try again.",
            detail: 'auth: signInAnonymously did not complete within '
                '${serverTimeout.inSeconds}s',
          ),
        )
        .whenComplete(() => _signingIn = null);
  }

  Future<String> _signIn() async {
    try {
      final cred = await _auth.signInAnonymously();
      final uid = cred.user?.uid;
      if (uid == null) {
        throw const OnlineException('Could not sign in. Try again.',
            detail: 'auth: signInAnonymously returned no user');
      }
      return uid;
    } on FirebaseAuthException catch (e) {
      final detail = 'auth ${e.code}: ${e.message}';
      debugPrint('Sign-in failed: $detail');
      // The most common cause by far is Anonymous sign-in not being enabled in
      // the Firebase console, so name it rather than showing a raw code.
      if (e.code == 'operation-not-allowed') {
        throw OnlineException(
          'Anonymous sign-in is not enabled for this app yet.',
          detail: detail,
        );
      }
      if (e.code == 'network-request-failed') {
        throw OnlineException.unreachable.withDetail(detail);
      }
      throw OnlineException(e.message ?? 'Could not sign in. Try again.',
          detail: detail);
    } on OnlineException {
      rethrow;
    } catch (e) {
      // e.g. a PlatformException from the native SDK.
      debugPrint('Sign-in failed: $e');
      throw OnlineException('Could not sign in. Try again.',
          detail: 'auth: $e');
    }
  }

  String _requireUid() {
    final uid = currentUid;
    if (uid == null) throw const OnlineException('Not signed in yet.');
    return uid;
  }

  /// Realtime Database hands back nested `Map<Object?, Object?>`, and turns a
  /// list whose keys are 0..n into an actual List — so seats need normalizing
  /// on the way in.
  Room? _roomFrom(Object? value) {
    if (value is! Map) return null;
    final json = value.map((k, v) => MapEntry(k.toString(), v));
    final seats = json['seats'];
    json['seats'] =
        (seats is List ? seats : (seats as Map?)?.values ?? const [])
            .whereType<Map>()
            .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
            .toList();
    try {
      return Room.fromJson(json);
    } catch (_) {
      // A payload we can't parse is treated as "no room" rather than crashing
      // whoever is watching it — same defensive stance as GameStorage.
      return null;
    }
  }

  static const _noSuchRoom = "That room code doesn't exist.";

  /// Apply [change] to the room atomically. [change] returns null to abort
  /// (with [reason] surfaced to the player).
  ///
  /// **A null `current` does NOT mean the room is missing.** Realtime Database
  /// runs a transaction handler first against the device's local cache, before
  /// asking the server — and a device that has never read this room (a guest
  /// joining by code) has nothing cached, so it sees null even though the room
  /// exists. Aborting there ends the transaction without ever contacting the
  /// server, which is exactly the "That room code doesn't exist" a guest got
  /// when this was first tried on two real devices. So on null we propose "no
  /// change": the server rejects that stale guess and re-runs the handler with
  /// the real room. Only if the room is genuinely gone does the null write
  /// reach the rules — which refuse it (see the room `.write` rule) — and that
  /// is when we report the room as missing.
  Future<Room> _mutate(
    String code,
    Room? Function(Room room) change, {
    String reason = 'That could not be done. Try again.',
  }) async {
    String? failure;
    final TransactionResult result;
    try {
      result = await _withTimeout(
          _ref(code).runTransaction((current) {
            if (current == null) return Transaction.success(null);
            final room = _roomFrom(current);
            if (room == null) {
              failure = _noSuchRoom;
              return Transaction.abort();
            }
            final next = change(room);
            if (next == null) {
              failure = reason;
              return Transaction.abort();
            }
            return Transaction.success(next.toJson());
          }),
          'a room update');
    } on FirebaseException catch (e) {
      throw OnlineException(await _roomExists(code) ? reason : _noSuchRoom,
          detail: 'database ${e.code}: ${e.message}');
    }

    if (!result.committed) {
      throw OnlineException(failure ?? reason);
    }
    final room = _roomFrom(result.snapshot.value);
    if (room == null) throw const OnlineException(_noSuchRoom);
    return room;
  }

  /// A server read, for telling "the rules refused this" apart from "there is
  /// no such room" after a transaction fails.
  Future<bool> _roomExists(String code) async {
    try {
      return (await _ref(code).get().timeout(serverTimeout)).exists;
    } catch (_) {
      return true; // Can't tell — don't claim the room is gone.
    }
  }

  @override
  Future<Room> createRoom({
    required String gameType,
    required String hostName,
  }) async {
    final uid = _requireUid();
    // Claim a code nobody holds. A transaction makes the claim atomic, so two
    // devices generating the same code can't both take it.
    for (var attempt = 0; attempt < 8; attempt++) {
      final code = RoomCode.generate(_random);
      final room = Room(
        code: code,
        gameType: gameType,
        hostUid: uid,
        status: RoomStatus.waiting,
        seats: const [],
      ).withSeat(name: hostName, occupantUid: uid)!;

      final TransactionResult result;
      try {
        result = await _withTimeout(
            _ref(code).runTransaction((current) {
              if (current != null) return Transaction.abort(); // taken
              return Transaction.success(room.toJson());
            }),
            'creating the room');
      } on FirebaseException catch (e) {
        debugPrint('createRoom failed: ${e.code} ${e.message}');
        throw OnlineException('Could not create a room. Try again.',
            detail: 'database ${e.code}: ${e.message}');
      }
      if (result.committed) return room;
    }
    throw const OnlineException('Could not create a room. Try again.');
  }

  @override
  Future<Room> joinRoom({required String code, required String name}) async {
    final uid = _requireUid();
    return _mutate(
      code,
      (room) {
        // Re-joining is a no-op rather than an error — a reconnect shouldn't
        // cost you your seat, even mid-match.
        if (room.seatOf(uid) != null) return room;
        if (room.status != RoomStatus.waiting) return null;
        return room.withSeat(name: name, occupantUid: uid);
      },
      reason: 'That room is full or the match already started.',
    );
  }

  @override
  Future<Room> addBot(String code) async {
    final uid = _requireUid();
    return _mutate(
      code,
      (room) {
        if (!room.isHost(uid)) return null;
        return room.withSeat(name: 'Bot ${room.seats.length + 1}', isBot: true);
      },
      reason: 'The room is full.',
    );
  }

  @override
  Future<Room> removeSeat(String code, int seatIndex) async {
    final uid = _requireUid();
    return _mutate(
      code,
      (room) {
        if (!room.isHost(uid) || seatIndex == 0) return null;
        return room.withoutSeat(seatIndex);
      },
      reason: "That seat can't be removed.",
    );
  }

  @override
  Future<Room> setSeatColor(String code, int seatIndex, int colorValue) async {
    final uid = _requireUid();
    return _mutate(
      code,
      (room) {
        final mine = room.seatOf(uid);
        final mayChange = room.isHost(uid) || mine?.index == seatIndex;
        if (!mayChange) return null;
        return room.withSeatColor(seatIndex, colorValue);
      },
      reason: 'You can only change your own colour.',
    );
  }

  @override
  Future<Room> startMatch(String code) async {
    final uid = _requireUid();
    return _mutate(
      code,
      (room) {
        if (!room.isHost(uid) || !room.canStart) return null;
        return room.started(_random.nextInt(Room.maxSeed));
      },
      reason: 'You need at least two players to start.',
    );
  }

  @override
  Future<void> finishMatch(String code) async {
    final uid = _requireUid();
    // Best effort: if it fails, a guest leaving keeps its seat, which the
    // host can still remove in the room before the rematch.
    try {
      await _mutate(code, (room) {
        if (!room.isHost(uid) || room.status != RoomStatus.inProgress) {
          return null;
        }
        return room.withStatus(RoomStatus.finished);
      });
    } on OnlineException catch (e) {
      debugPrint('finishMatch: $e');
    }
  }

  @override
  Future<Room> rematch(String code, {String? winner}) async {
    final uid = _requireUid();
    // The old log goes FIRST, before the room is back to waiting, so the
    // next round starts from an empty log. The room is finished by now (see
    // finishMatch), and the rules accept new actions only in progress.
    try {
      await _withTimeout(_match(code).remove(), 'clearing the old match');
    } on FirebaseException catch (e) {
      throw const OnlineException("Couldn't start the rematch. Try again.")
          .withDetail('database ${e.code}: ${e.message}');
    }
    return _mutate(
      code,
      (room) => room.isHost(uid) ? room.rematched(winner: winner) : null,
      reason: 'Only the host can start a rematch.',
    );
  }

  @override
  Future<void> leaveRoom(String code) async {
    final uid = currentUid;
    if (uid == null) return;
    final ref = _ref(code);
    // A host closing the room also drops its match log. That has to happen
    // FIRST: the rules only let the room's host delete it, and once the room
    // is gone there's no host left to check against. Best effort — a failure
    // only leaves harmless garbage behind.
    try {
      final snapshot = await ref.get();
      if (_roomFrom(snapshot.value)?.isHost(uid) ?? false) {
        await _match(code).remove();
      }
    } catch (_) {}
    try {
      await ref.runTransaction((current) {
        // Null may just be a cold local cache — see [_mutate].
        if (current == null) return Transaction.success(null);
        final room = _roomFrom(current);
        if (room == null) return Transaction.abort();
        // No host, no room — everyone else's watcher sees it disappear.
        if (room.isHost(uid)) return Transaction.success(null);
        // Mid-match a guest keeps its seat — see OnlineBackend.leaveRoom.
        // Once the match is over (finished) it's freed, as before a start.
        if (room.status == RoomStatus.inProgress) return Transaction.abort();
        final seat = room.seatOf(uid);
        if (seat == null) return Transaction.abort();
        return Transaction.success(room.withoutSeat(seat.index).toJson());
      });
    } on FirebaseException {
      // The rules refuse the "no change" write when the room is already gone —
      // and leaving a room that no longer exists is already done.
      if (await _roomExists(code)) rethrow;
    }
  }

  // --- In-match traffic ------------------------------------------------------
  //
  // Lives at /matches/<CODE>, NOT under /rooms/<CODE>: every room edit above
  // rewrites the whole room object in a transaction, which would wipe any
  // child it doesn't know about.

  DatabaseReference _match(String code) =>
      _db.ref('matches/${RoomCode.normalize(code)}');

  @override
  Future<void> sendEmote(String code, MatchEmote emote) async {
    try {
      await _withTimeout(
          _match(code).child('emotes').push().set(emote.toJson()), 'an emote');
    } on FirebaseException catch (e) {
      throw OnlineException.unexpected
          .withDetail('database ${e.code}: ${e.message}');
    }
  }

  @override
  Stream<MatchEmote> watchEmotes(String code) {
    final ref = _match(code).child('emotes');
    // Push keys sort by the time they were made, so a key minted now (nothing
    // is written) marks "from here on": older emotes are not replayed.
    final now = ref.push().key!;
    return ref
        .orderByKey()
        .startAfter(now)
        .onChildAdded
        .map((event) => MatchEmote.tryParse(event.snapshot.value))
        .where((e) => e != null)
        .cast<MatchEmote>();
  }

  /// Log keys are 'a' + zero-padded seq: a non-numeric key stops Realtime
  /// Database turning the log into a List, and the padding makes key order
  /// equal seq order.
  static String _actionKey(int seq) => 'a${seq.toString().padLeft(6, '0')}';

  @override
  Future<void> publishAction(String code, MatchAction action) async {
    _requireUid();
    final result = await _match(code)
        .child('actions/${_actionKey(action.seq)}')
        .runTransaction((current) {
      if (current != null) return Transaction.abort(); // seq already taken
      return Transaction.success(action.toJson());
    });
    if (!result.committed) {
      throw const OnlineException('That move is out of order.');
    }
  }

  @override
  Stream<MatchAction> watchActions(String code) => _match(code)
      .child('actions')
      .orderByKey()
      .onChildAdded
      .map((e) => MatchAction.tryParse(e.snapshot.value))
      .where((a) => a != null)
      .cast<MatchAction>();

  @override
  Future<int> actionCount(String code) async {
    final snapshot = await _match(code).child('actions').get();
    return snapshot.children.length;
  }

  // Presence at /presence/<CODE>/<uid> = true. Each device writes only its own
  // entry, and asks the server to delete it when the connection drops
  // (`onDisconnect`) — that's what turns a killed app into "away".

  DatabaseReference _presence(String code) =>
      _db.ref('presence/${RoomCode.normalize(code)}');

  /// Live `.info/connected` listeners, one per match this device is present
  /// in. `onDisconnect` clears our mark when the connection drops, but nothing
  /// puts it back when the connection returns — without this, a phone on
  /// flaky Wi-Fi would stay "away" (and have its turns played by the host)
  /// for the rest of the match. This is Firebase's standard presence pattern.
  final Map<String, StreamSubscription<DatabaseEvent>> _presenceKeepers = {};

  @override
  Future<void> setPresence(String code, String uid,
      {required bool online}) async {
    final key = '${RoomCode.normalize(code)}/$uid';
    final ref = _presence(code).child(uid);
    await _presenceKeepers.remove(key)?.cancel();
    if (online) {
      _presenceKeepers[key] =
          _db.ref('.info/connected').onValue.listen((event) async {
        if (event.snapshot.value != true) return;
        try {
          // Register the removal BEFORE marking present, so there's no window
          // where we're marked present with nothing to clean it up.
          await ref.onDisconnect().remove();
          await ref.set(true);
        } catch (_) {
          // Next reconnect will try again.
        }
      });
    } else {
      await ref.onDisconnect().cancel();
      await ref.remove();
    }
  }

  @override
  Stream<Set<String>> watchPresence(String code) =>
      _presence(code).onValue.map((event) {
        final value = event.snapshot.value;
        if (value is! Map) return <String>{};
        return value.keys.map((k) => k.toString()).toSet();
      });

  @override
  Future<void> sendIntent(String code, MatchIntent intent) async {
    _requireUid();
    await _match(code).child('intents').push().set(intent.toJson());
  }

  @override
  Stream<MatchIntent> watchIntents(String code) => _match(code)
      .child('intents')
      .onChildAdded
      .map((e) => MatchIntent.tryParse(e.snapshot.value))
      .where((i) => i != null)
      .cast<MatchIntent>();

  @override
  Stream<Room?> watchRoom(String code) =>
      _ref(code).onValue.map((event) => _roomFrom(event.snapshot.value));

  @override
  Future<void> dispose() async {
    for (final sub in _presenceKeepers.values) {
      await sub.cancel();
    }
    _presenceKeepers.clear();
    // Room streams are owned by their listeners (the StreamBuilder cancels on
    // dispose), and the anonymous session is deliberately kept so a reconnect
    // returns to the same uid — and therefore the same seat.
  }
}
