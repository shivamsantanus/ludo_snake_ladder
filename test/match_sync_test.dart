import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/match_sync.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/network_session.dart';
import 'package:ludo_snake_ladder/core/online/online_backend.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_match_engine.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_match_engine.dart';

/// Let streams, microtasks and zero-length engine delays all run out.
Future<void> settle() async {
  for (var i = 0; i < 60; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// A started room with a host ('host', seat p0) and a guest ('guest', p1),
/// plus optional bots, all on ONE in-memory backend.
Future<(MemoryOnlineBackend, Room)> startedRoom(String gameType,
    {int bots = 0, MemoryOnlineBackend? using}) async {
  final backend = using ?? MemoryOnlineBackend(random: Random(7));
  backend.debugSignInAs('host');
  var room = await backend.createRoom(gameType: gameType, hostName: 'Hana');
  backend.debugSignInAs('guest');
  await backend.joinRoom(code: room.code, name: 'Gus');
  backend.debugSignInAs('host');
  for (var i = 0; i < bots; i++) {
    await backend.addBot(room.code);
  }
  room = await backend.startMatch(room.code);
  return (backend, room);
}

/// Fails the next [failNext] action writes, like a network blip would.
class _FlakyBackend extends MemoryOnlineBackend {
  _FlakyBackend() : super(random: Random(7));
  int failNext = 0;

  @override
  Future<void> publishAction(String code, MatchAction action) async {
    if (failNext > 0) {
      failNext--;
      throw const OnlineException('Network disconnect.');
    }
    return super.publishAction(code, action);
  }
}

LudoGame fastLudo(Room room) => LudoGame(room.players)
  ..rollRevealDelay = Duration.zero
  ..stepDelay = Duration.zero
  ..enterDelay = Duration.zero
  ..homeLeapDelay = Duration.zero
  ..captureDelay = Duration.zero
  ..noMoveLinger = Duration.zero;

SnakeLadderGame fastSnl(Room room) =>
    SnakeLadderGame(room.players, rng: Random(room.matchSeed))
      ..diceSettle = Duration.zero
      ..stepDelay = Duration.zero
      ..ladderClimb = Duration.zero
      ..snakeSlide = Duration.zero
      ..noMoveLinger = Duration.zero;

MatchSync syncFor(
  MemoryOnlineBackend backend,
  Room room,
  String uid,
  MatchEngine engine, {
  int seed = 1,
  Duration proxyDelay = Duration.zero,
  Duration absentGrace = const Duration(hours: 1),
  Duration forfeitAfter = const Duration(hours: 1),
}) =>
    MatchSync(
      backend: backend,
      code: room.code,
      session: NetworkSession.forUid(room, uid)!,
      engine: engine,
      localUid: uid,
      seatOwners: room.seatOwners,
      hostUid: room.hostUid,
      round: room.round,
      dice: Dice(seed: seed),
      // Tests pick tokens explicitly; keep the idle timers out of the way.
      humanAutoPick: const Duration(hours: 1),
      botAutoPick: Duration.zero,
      proxyDelay: proxyDelay,
      absentGrace: absentGrace,
      forfeitAfter: forfeitAfter,
    )..start();

/// One step of play: whichever of [syncs] may act, does.
Future<void> step(List<MatchSync> syncs) async {
  for (final s in syncs) {
    if (s.canRoll) {
      s.requestRoll();
      break;
    }
    if (s.canSelect) {
      s.requestSelect(s.engine.autoPickTokenId());
      break;
    }
  }
  await settle();
}

/// Drive whichever device may act until the game ends (or [maxSteps]),
/// checking after every step that both engines agree.
Future<void> playOut(
  List<MatchSync> syncs,
  bool Function() finished,
  void Function() expectInSync, {
  int maxSteps = 600,
}) async {
  for (var step = 0; step < maxSteps && !finished(); step++) {
    for (final s in syncs) {
      if (s.canRoll) {
        s.requestRoll();
        break;
      }
      if (s.canSelect) {
        s.requestSelect(s.engine.autoPickTokenId());
        break;
      }
    }
    await settle();
    expectInSync();
  }
}

void main() {
  group('Room match setup', () {
    test('starting a match fixes a shared seed', () async {
      final (_, room) = await startedRoom(GameStorage.snakeLadder);
      expect(room.status, RoomStatus.inProgress);
      expect(room.matchSeed, isNotNull);
      final back = Room.fromJson(room.toJson());
      expect(back.matchSeed, room.matchSeed);
    });

    test('seatOwners maps human seats to their device, skipping bots',
        () async {
      final (_, room) = await startedRoom(GameStorage.ludo, bots: 1);
      expect(room.seatOwners, {'p0': 'host', 'p1': 'guest'});
    });

    test('the seed gives every device the same Snakes & Ladders board',
        () async {
      final (_, room) = await startedRoom(GameStorage.snakeLadder);
      final a = fastSnl(room);
      final b = fastSnl(room);
      expect(a.snakes, b.snakes);
      expect(a.ladders, b.ladders);
    });
  });

  group('MatchAction / MatchIntent wire format', () {
    test('round-trip and reject garbage', () {
      const action = MatchAction(
          seq: 3, playerId: 'p1', type: MatchActionType.select, value: 2);
      expect(MatchAction.tryParse(action.toJson()).toString(),
          action.toString());
      expect(MatchAction.tryParse({'seq': 'x'}), isNull);
      expect(MatchAction.tryParse(null), isNull);

      const intent = MatchIntent(
          uid: 'u', playerId: 'p0', type: MatchActionType.roll, basedOn: 4);
      expect(MatchIntent.tryParse(intent.toJson()).toString(),
          intent.toString());
      expect(MatchIntent.tryParse({'type': 'fly'}), isNull);
    });
  });

  group('Ludo online sync', () {
    late MemoryOnlineBackend backend;
    late Room room;
    late LudoGame hostGame, guestGame;
    late MatchSync host, guest;

    setUp(() async {
      (backend, room) = await startedRoom(GameStorage.ludo);
      hostGame = fastLudo(room);
      guestGame = fastLudo(room);
      host = syncFor(backend, room, 'host', LudoMatchEngine(hostGame));
      guest = syncFor(backend, room, 'guest', LudoMatchEngine(guestGame),
          seed: 999); // a guest's own dice must never matter
      await settle();
    });

    tearDown(() {
      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });

    void expectInSync() {
      expect(guestGame.toJson(), hostGame.toJson());
      expect(guest.appliedCount, host.appliedCount);
    }

    test('only the seat owner may roll', () {
      expect(hostGame.currentPlayer.id, 'p0');
      expect(host.canRoll, isTrue);
      expect(guest.canRoll, isFalse);
    });

    test('a host roll replays identically on the guest', () async {
      host.requestRoll();
      await settle();
      expect(host.appliedCount, 1);
      expect(host.rollSignal, 1);
      expect(guest.rollSignal, 1);
      expectInSync();
    });

    test('engines turn off their own auto-pick timer', () {
      expect(hostGame.autoMoveEnabled, isFalse);
      expect(guestGame.autoMoveEnabled, isFalse);
    });

    test('a full match stays identical on both devices', () async {
      await playOut([host, guest], () => hostGame.winnerId != null,
          expectInSync,
          maxSteps: 2000);
      expect(hostGame.winnerId, isNotNull,
          reason: 'the match should reach a winner');
      expect(guestGame.winnerId, hostGame.winnerId);
      // Both devices really took turns, so guest intents went through.
      expect(host.appliedCount, greaterThan(20));
    });

    test('an unanswered token choice is auto-picked by the turn owner only',
        () async {
      host.humanAutoPick = Duration.zero;
      guest.humanAutoPick = Duration.zero;
      // Only ever roll — every multi-token choice must resolve itself.
      for (var step = 0; step < 2000 && hostGame.winnerId == null; step++) {
        if (host.canRoll) host.requestRoll();
        if (guest.canRoll) guest.requestRoll();
        await settle();
        expectInSync();
      }
      expect(hostGame.winnerId, isNotNull);
    });

    test('a forged intent for someone else\'s seat is dropped', () async {
      // It's p0's (host's) turn; the guest tries to roll as p0.
      await backend.sendIntent(
        room.code,
        const MatchIntent(
            uid: 'guest',
            playerId: 'p0',
            type: MatchActionType.roll,
            basedOn: 0),
      );
      await settle();
      expect(host.appliedCount, 0);
      expectInSync();
    });

    test('a duplicate or stale guest intent only moves once', () async {
      // Pass the turn to the guest: keep rolling for the host until it's p1's.
      while (hostGame.currentPlayer.id != 'p1') {
        if (host.canRoll) host.requestRoll();
        if (host.canSelect) host.requestSelect(hostGame.autoPickToken().id);
        await settle();
      }
      final before = host.appliedCount;
      final dup = MatchIntent(
          uid: 'guest',
          playerId: 'p1',
          type: MatchActionType.roll,
          basedOn: before);
      await backend.sendIntent(room.code, dup);
      await backend.sendIntent(room.code, dup);
      await settle();
      expect(host.appliedCount, before + 1);
      expectInSync();
    });
  });

  group('bot seats online', () {
    test('only the host may act for a bot seat', () async {
      final (backend, room) = await startedRoom(GameStorage.ludo, bots: 1);
      final hostGame = fastLudo(room);
      final guestGame = fastLudo(room);
      final host = syncFor(backend, room, 'host', LudoMatchEngine(hostGame));
      final guest =
          syncFor(backend, room, 'guest', LudoMatchEngine(guestGame));
      await settle();

      // Drive until it's the bot's (p2) turn.
      while (hostGame.currentPlayer.id != 'p2') {
        for (final s in [host, guest]) {
          if (s.canRoll) s.requestRoll();
          if (s.canSelect) s.requestSelect(s.engine.autoPickTokenId());
        }
        await settle();
      }
      expect(host.canRoll, isTrue);
      expect(guest.canRoll, isFalse);

      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });
  });

  group('Phase D — robustness', () {
    late MemoryOnlineBackend backend;
    late Room room;
    late LudoGame hostGame;
    late MatchSync host;
    final cleanup = <VoidCallback>[];

    setUp(() async {
      (backend, room) = await startedRoom(GameStorage.ludo);
      hostGame = fastLudo(room);
      host = syncFor(backend, room, 'host', LudoMatchEngine(hostGame));
      cleanup
        ..clear()
        ..add(hostGame.dispose)
        ..add(host.dispose);
    });

    tearDown(() {
      for (final c in cleanup.reversed) {
        c();
      }
    });

    (LudoGame, MatchSync) joinGuest({LudoGame? game, Duration? grace}) {
      final g = game ?? fastLudo(room);
      final s = syncFor(backend, room, 'guest', LudoMatchEngine(g),
          absentGrace: grace ?? const Duration(hours: 1));
      cleanup
        ..add(g.dispose)
        ..add(s.dispose);
      return (g, s);
    }

    test('a rejoining device fast-forwards to the current state', () async {
      // Keep the host from covering the guest's turns while it's gone, so the
      // log stops moving and "caught up" has a fixed target.
      host.proxyDelay = const Duration(hours: 1);
      final (_, guest) = joinGuest();
      await settle();
      for (var i = 0; i < 40 && hostGame.winnerId == null; i++) {
        await step([host, guest]);
      }
      expect(host.appliedCount, greaterThan(10));
      guest.dispose(); // the app is killed…

      // …and relaunched: a fresh engine with NORMAL pacing.
      final reborn = LudoGame(room.players);
      final (_, back) = joinGuest(game: reborn);
      expect(back.isCatchingUp, isTrue);
      expect(back.canRoll, isFalse);
      // Dozens of moves to replay. With fast-forward each hop is a zero-length
      // delay, so this finishes in a few thousand event-loop turns; at normal
      // pacing (130ms a hop) it could not.
      for (var i = 0; i < 5000 && back.isCatchingUp; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      await settle();

      expect(back.isCatchingUp, isFalse);
      expect(back.appliedCount, host.appliedCount);
      expect(reborn.toJson(), hostGame.toJson());
      // Caught up silently, then pacing restored for live play.
      expect(back.rollSignal, 0);
      expect(reborn.stepDelay, const Duration(milliseconds: 130));
      expect(reborn.captureDelay, const Duration(milliseconds: 720));
    });

    test('the host plays an away player\'s turns so the match never stalls',
        () async {
      final (_, guest) = joinGuest();
      await settle();
      guest.dispose(); // seen once, now gone → away at once
      await settle();

      expect(host.isAway('p1'), isTrue);
      for (var i = 0; i < 2000 && hostGame.winnerId == null; i++) {
        await step([host]); // only the host ever acts
        if (hostGame.currentPlayer.id == 'p1') {
          expect(host.statusText, 'Gus is away — playing for them');
        }
      }
      expect(hostGame.winnerId, isNotNull);
    });

    // R1 device pass: a locked phone stayed "present" (its connection was
    // still open) while its frozen app couldn't roll, so the die sat stuck.
    test('a backgrounded phone is away at once and back on resume', () async {
      final (_, guest) = joinGuest();
      await settle();
      expect(host.isAway('p1'), isFalse);

      guest.setForeground(false); // screen locked
      await settle();
      expect(host.isAway('p1'), isTrue);
      // The host plays Gus's turns instead of waiting on a frozen phone: a
      // few rounds go by with only the host acting.
      final at = host.appliedCount;
      for (var i = 0; i < 40; i++) {
        await step([host]);
      }
      expect(host.appliedCount, greaterThan(at + 20));

      guest.setForeground(true); // unlocked
      await settle();
      expect(host.isAway('p1'), isFalse);
      // Gus plays his own turns again: on his turn the host now waits.
      for (var i = 0; i < 200 && hostGame.currentPlayer.id != 'p1'; i++) {
        await step([host]);
      }
      expect(hostGame.currentPlayer.id, 'p1');
      final waiting = host.appliedCount;
      await step([host]);
      expect(host.appliedCount, waiting, reason: 'Gus is back; his move');
    });

    // R1 two-phone pass: after several covered turns the match froze. A
    // failed cover write rolled the log back but never re-armed the cover.
    test('a failed cover write is retried, not frozen', () async {
      final flaky = _FlakyBackend();
      final (_, r) = await startedRoom(GameStorage.ludo, using: flaky);
      final g = fastLudo(r);
      // A real (short) cover delay, so play stops on the away guest's turn.
      const cover = Duration(milliseconds: 150);
      final h = syncFor(flaky, r, 'host', LudoMatchEngine(g),
          proxyDelay: cover);
      final gg = fastLudo(r);
      final guest = syncFor(flaky, r, 'guest', LudoMatchEngine(gg));
      cleanup.addAll([g.dispose, h.dispose, gg.dispose, guest.dispose]);
      await settle();
      guest.setForeground(false);
      await settle();
      while (g.currentPlayer.id != 'p1') {
        await step([h]);
      }
      final before = h.appliedCount;
      var sawError = false;
      void watch() => sawError |= h.error != null;
      h.addListener(watch);
      flaky.failNext = 1; // the cover write is lost
      // Poll (no fixed timings: a loaded test machine runs late).
      for (var i = 0; i < 40 && h.appliedCount == before; i++) {
        await Future<void>.delayed(cover);
        await settle();
      }
      h.removeListener(watch);
      expect(flaky.failNext, 0, reason: 'the cover write did fail once');
      expect(sawError, isTrue);
      expect(h.appliedCount, greaterThan(before), reason: 'cover retried');
      expect(h.error, isNull, reason: 'the error clears once moves flow');
    });

    test('a seat that never showed up is only away after the grace period',
        () async {
      // Nobody joins as the guest. Pass the turn to p1.
      while (hostGame.currentPlayer.id != 'p1') {
        await step([host]);
      }
      final at = host.appliedCount;
      await settle();
      expect(host.isAway('p1'), isFalse);
      expect(host.appliedCount, at, reason: 'still waiting for Gus');
      expect(host.statusText, 'Waiting for Gus…');

      // Same situation with no grace (a host device restarting with a zero
      // grace period): the host covers straight away.
      final quickGame = fastLudo(room);
      final quick = MatchSync(
        backend: backend,
        code: room.code,
        session: NetworkSession.forUid(room, 'host')!,
        engine: LudoMatchEngine(quickGame),
        localUid: 'host',
        seatOwners: room.seatOwners,
        hostUid: room.hostUid,
        proxyDelay: Duration.zero,
        absentGrace: Duration.zero,
      );
      cleanup
        ..add(quickGame.dispose)
        ..add(quick.dispose);
      host.dispose();
      quick.start();
      await settle();
      expect(quick.appliedCount, greaterThan(at));
    });

    test('a guest sees whose turn it is and when the host is gone', () async {
      final (_, guest) = joinGuest();
      await settle();
      expect(host.statusText, isNull, reason: "it's the host's own turn");
      expect(guest.statusText, 'Waiting for Hana…');

      await backend.setPresence(room.code, 'host', online: false);
      await settle();
      expect(guest.statusText, contains('Lost touch with the host'));
    });

    test('the host closing the room ends the match for guests', () async {
      final (_, guest) = joinGuest();
      await settle();
      backend.debugSignInAs('host');
      await backend.leaveRoom(room.code);
      await settle();

      expect(guest.roomClosed, isTrue);
      expect(guest.statusText, 'The host closed the room.');
      expect(guest.canRoll, isFalse);
    });
  });

  group('Phase D — seats survive the match', () {
    test('a guest leaving mid-match keeps the seat and can rejoin', () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      backend.debugSignInAs('guest');
      await backend.leaveRoom(room.code);

      final rejoined =
          await backend.joinRoom(code: room.code, name: 'Gus again');
      expect(rejoined.seats, hasLength(2));
      expect(rejoined.seatOf('guest')!.playerId, 'p1');
      expect(rejoined.status, RoomStatus.inProgress);
    });

    test('a stranger still cannot join a match in progress', () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      backend.debugSignInAs('stranger');
      expect(
        () => backend.joinRoom(code: room.code, name: 'Zed'),
        throwsA(isA<OnlineException>()),
      );
    });
  });

  group('Snakes & Ladders online sync', () {
    test('a full match stays identical on both devices', () async {
      final (backend, room) = await startedRoom(GameStorage.snakeLadder);
      final hostGame = fastSnl(room);
      final guestGame = fastSnl(room);
      final host =
          syncFor(backend, room, 'host', SnakeLadderMatchEngine(hostGame));
      final guest = syncFor(
          backend, room, 'guest', SnakeLadderMatchEngine(guestGame),
          seed: 42);
      await settle();

      await playOut(
        [host, guest],
        () => hostGame.winnerId != null,
        () {
          expect(guestGame.positions, hostGame.positions);
          expect(guestGame.turnManager.currentIndex,
              hostGame.turnManager.currentIndex);
        },
        maxSteps: 1500,
      );
      expect(hostGame.winnerId, isNotNull);
      expect(guestGame.winnerId, hostGame.winnerId);

      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });
  });

  group('Snakes & Ladders play on for places online (F19)', () {
    test('3 seats: places and play-on stay identical on both devices',
        () async {
      final (backend, room) =
          await startedRoom(GameStorage.snakeLadder, bots: 1);
      final hostGame = fastSnl(room);
      final guestGame = fastSnl(room);
      // Start everyone near the top on both devices so the match runs on
      // past the first finish quickly.
      for (final g in [hostGame, guestGame]) {
        for (final id in g.positions.keys) {
          g.positions[id] = 94;
        }
      }
      final host =
          syncFor(backend, room, 'host', SnakeLadderMatchEngine(hostGame));
      final guest = syncFor(
          backend, room, 'guest', SnakeLadderMatchEngine(guestGame),
          seed: 42);
      await settle();

      var sawPlayOn = false;
      await playOut([host, guest], () => hostGame.winnerId != null, () {
        expect(guestGame.toJson(), hostGame.toJson());
        if (hostGame.finishOrder.length == 1 && hostGame.winnerId == null) {
          sawPlayOn = true;
          expect(hostGame.turnManager.currentPlayer.id,
              isNot(hostGame.finishOrder.first));
        }
      }, maxSteps: 2000);

      expect(sawPlayOn, isTrue, reason: 'the match went on after 1st place');
      expect(hostGame.finishOrder, hasLength(2));
      expect(guestGame.finishOrder, hostGame.finishOrder);
      expect(hostGame.winnerId, hostGame.finishOrder.first);
      expect(guestGame.ranking.map((p) => p.id),
          hostGame.ranking.map((p) => p.id));

      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });
  });

  group('Ludo play on for places online (F16)', () {
    test('3 seats: places and play-on stay identical on both devices',
        () async {
      final (backend, room) = await startedRoom(GameStorage.ludo, bots: 1);
      final hostGame = fastLudo(room);
      final guestGame = fastLudo(room);
      // Start every token near home on both devices so two players finish
      // quickly: the match then runs on past the first finish.
      for (final g in [hostGame, guestGame]) {
        for (final list in g.tokens.values) {
          for (final t in list) {
            t.steps = 50;
          }
        }
      }
      final host = syncFor(backend, room, 'host', LudoMatchEngine(hostGame));
      final guest =
          syncFor(backend, room, 'guest', LudoMatchEngine(guestGame));
      await settle();

      var sawPlayOn = false;
      await playOut([host, guest], () => hostGame.winnerId != null, () {
        expect(guestGame.toJson(), hostGame.toJson());
        if (hostGame.finishOrder.length == 1 && hostGame.winnerId == null) {
          sawPlayOn = true;
          // The finisher is out of the turn order on both devices.
          expect(hostGame.currentPlayer.id, isNot(hostGame.finishOrder.first));
        }
      }, maxSteps: 2000);

      expect(sawPlayOn, isTrue, reason: 'the match went on after 1st place');
      expect(hostGame.finishOrder, hasLength(2));
      expect(guestGame.finishOrder, hostGame.finishOrder);
      expect(hostGame.winnerId, hostGame.finishOrder.first);
      expect(guestGame.ranking.map((p) => p.id),
          hostGame.ranking.map((p) => p.id));

      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });
  });

  group('F15 — a player gone 2 minutes is out', () {
    // Short stand-in for the real 2 minutes.
    const out = Duration(milliseconds: 300);
    final cleanup = <VoidCallback>[];
    tearDown(() {
      for (final c in cleanup.reversed) {
        c();
      }
      cleanup.clear();
    });

    /// Poll until [done] (a loaded machine runs timers late).
    Future<void> waitFor(bool Function() done, {int tries = 60}) async {
      for (var i = 0; i < tries && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await settle();
      }
    }

    (LudoGame, MatchSync) ludoOn(MemoryOnlineBackend b, Room r, String uid) {
      final g = fastLudo(r);
      final s = syncFor(b, r, uid, LudoMatchEngine(g), forfeitAfter: out);
      cleanup.addAll([g.dispose, s.dispose]);
      return (g, s);
    }

    /// Host + two guests ('guest' p1, 'guest2' p2), all human.
    Future<(MemoryOnlineBackend, Room)> threeHumans(String type) async {
      final b = MemoryOnlineBackend(random: Random(7));
      b.debugSignInAs('host');
      var r = await b.createRoom(gameType: type, hostName: 'Hana');
      b.debugSignInAs('guest');
      await b.joinRoom(code: r.code, name: 'Gus');
      b.debugSignInAs('guest2');
      await b.joinRoom(code: r.code, name: 'Ivy');
      b.debugSignInAs('host');
      r = await b.startMatch(r.code);
      return (b, r);
    }

    test('wire format: a forfeit round-trips; unknown types still drop', () {
      const a = MatchAction(
          seq: 4, playerId: 'p2', type: MatchActionType.forfeit, value: 0);
      final back = MatchAction.tryParse(a.toJson())!;
      expect(back.type, MatchActionType.forfeit);
      expect(back.playerId, 'p2');
      expect(
          MatchAction.tryParse(
              {'seq': 1, 'playerId': 'p1', 'type': 'kick', 'value': 0}),
          isNull);
    });

    test('2 players: a guest away too long is out and the host wins',
        () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      final (hostGame, host) = ludoOn(backend, room, 'host');
      final (guestGame, guest) = ludoOn(backend, room, 'guest');
      await settle();
      expect(host.awayLeft('p1'), isNull);

      guest.setForeground(false); // locked, and never comes back in time
      await settle();
      final left = host.awayLeft('p1');
      expect(left, isNotNull);
      expect(left! <= out, isTrue);
      expect(host.awayLeft('p0'), isNull, reason: 'never for itself');

      await waitFor(() => hostGame.winnerId != null);
      expect(hostGame.hasLeft('p1'), isTrue);
      expect(hostGame.winnerId, 'p0');
      // The guest's engine replayed the same forfeit: it knows it's out.
      expect(guestGame.toJson(), hostGame.toJson());
      expect(guest.removed, isTrue);
      expect(guest.endedHere, isTrue);
      expect(host.removed, isFalse);
      expect(host.awayLeft('p1'), isNull, reason: 'out: no more clock');
    });

    test('3 players: the seat is skipped and the rest play on', () async {
      final (backend, room) = await threeHumans(GameStorage.ludo);
      final (hostGame, host) = ludoOn(backend, room, 'host');
      final (gusGame, gus) = ludoOn(backend, room, 'guest');
      final (_, ivy) = ludoOn(backend, room, 'guest2');
      await settle();

      ivy.setForeground(false);
      await settle();
      // Every other device counts Ivy down.
      expect(gus.awayLeft('p2'), isNotNull);
      expect(host.awayLeft('p2'), isNotNull);

      await waitFor(() => hostGame.hasLeft('p2'));
      expect(hostGame.hasLeft('p2'), isTrue);
      expect(hostGame.winnerId, isNull, reason: 'two still playing');
      expect(gusGame.toJson(), hostGame.toJson());
      expect(ivy.removed, isTrue);
      expect(gus.awayLeft('p2'), isNull);

      // Play on: Ivy never gets a turn again, and both engines agree.
      for (var i = 0; i < 120 && hostGame.winnerId == null; i++) {
        await step([host, gus]);
        expect(hostGame.currentPlayer.id, isNot('p2'));
        expect(gusGame.toJson(), hostGame.toJson());
      }
    });

    test('coming back resets the clock', () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      final (hostGame, host) = ludoOn(backend, room, 'host');
      final (_, guest) = ludoOn(backend, room, 'guest');
      await settle();

      guest.setForeground(false);
      await settle();
      await Future<void>.delayed(out * 0.6);
      guest.setForeground(true); // back before time's up
      await settle();
      expect(host.awayLeft('p1'), isNull);

      guest.setForeground(false); // away again: a fresh full clock
      await settle();
      expect(host.awayLeft('p1')! > out * 0.6, isTrue);
      await Future<void>.delayed(out * 0.6);
      await settle();
      expect(hostGame.hasLeft('p1'), isFalse,
          reason: 'more than the limit in total, but not in one go');
    });

    test('the host away too long ends the match for guests, no winner',
        () async {
      final (backend, room) = await startedRoom(GameStorage.snakeLadder);
      final g = fastSnl(room);
      final guest = syncFor(backend, room, 'guest', SnakeLadderMatchEngine(g),
          forfeitAfter: out);
      cleanup.addAll([g.dispose, guest.dispose]);
      await backend.setPresence(room.code, 'host', online: true);
      await settle();

      await backend.setPresence(room.code, 'host', online: false);
      await settle();
      expect(guest.awayLeft('p0'), isNotNull);
      expect(guest.statusText, contains('Lost touch with the host'));

      await waitFor(() => guest.hostLeft);
      expect(guest.hostLeft, isTrue);
      expect(guest.endedHere, isTrue);
      expect(guest.statusText, 'The host left.');
      expect(g.winnerId, isNull);
      expect(guest.canRoll, isFalse);
    });

    test('Snakes & Ladders: the piece leaves and engines agree', () async {
      final (backend, room) = await threeHumans(GameStorage.snakeLadder);
      final games = <SnakeLadderGame>[];
      final syncs = <MatchSync>[];
      for (final uid in ['host', 'guest', 'guest2']) {
        final g = fastSnl(room);
        final s = syncFor(backend, room, uid, SnakeLadderMatchEngine(g),
            forfeitAfter: out);
        cleanup.addAll([g.dispose, s.dispose]);
        games.add(g);
        syncs.add(s);
      }
      await settle();
      syncs[1].setForeground(false); // Gus
      await waitFor(() => games[0].hasLeft('p1'));
      expect(games[0].hasLeft('p1'), isTrue);
      expect(games[2].toJson(), games[0].toJson());
      expect(syncs[1].removed, isTrue);
      for (var i = 0; i < 60 && games[0].winnerId == null; i++) {
        await step([syncs[0], syncs[2]]);
        expect(games[0].turnManager.currentPlayer.id, isNot('p1'));
        expect(games[2].toJson(), games[0].toJson());
      }
    });

    test("a guest can't forfeit anyone", () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      final (hostGame, host) = ludoOn(backend, room, 'host');
      await settle();
      await backend.sendIntent(
        room.code,
        const MatchIntent(
            uid: 'guest',
            playerId: 'p0',
            type: MatchActionType.forfeit,
            basedOn: 0),
      );
      await settle();
      expect(host.appliedCount, 0);
      expect(hostGame.hasLeft('p0'), isFalse);
    });
  });

  // F5: rematch keeps the room.
  group('F5 — rematch in the same room', () {
    test('the host marks the room finished when the match ends', () async {
      final (backend, room) = await startedRoom(GameStorage.snakeLadder);
      final hostGame = fastSnl(room);
      final guestGame = fastSnl(room);
      final host =
          syncFor(backend, room, 'host', SnakeLadderMatchEngine(hostGame));
      final guest = syncFor(
          backend, room, 'guest', SnakeLadderMatchEngine(guestGame),
          seed: 42);
      await settle();
      expect((await backend.watchRoom(room.code).first)!.status,
          RoomStatus.inProgress);

      await playOut([host, guest], () => hostGame.winnerId != null, () {},
          maxSteps: 1500);
      await settle();
      expect(hostGame.winnerId, isNotNull);
      expect((await backend.watchRoom(room.code).first)!.status,
          RoomStatus.finished);
      expect(host.rematched, isFalse, reason: 'finished is not a new round');

      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();
    });

    test('a rematch ends both boards; the next round starts from scratch',
        () async {
      final (backend, room) = await startedRoom(GameStorage.ludo);
      final hostGame = fastLudo(room);
      final guestGame = fastLudo(room);
      final host = syncFor(backend, room, 'host', LudoMatchEngine(hostGame));
      final guest = syncFor(
          backend, room, 'guest', LudoMatchEngine(guestGame),
          seed: 42);
      await settle();
      // A few moves into round 1.
      for (var i = 0; i < 6; i++) {
        await step([host, guest]);
      }
      expect(host.appliedCount, greaterThan(0));

      backend.debugSignInAs('host');
      final next = await backend.rematch(room.code, winner: 'Hana');
      await settle();
      for (final s in [host, guest]) {
        expect(s.rematched, isTrue);
        expect(s.endedHere, isTrue, reason: 'leaving is free now');
        expect(s.canRoll, isFalse);
        expect(s.roomClosed, isFalse);
      }
      host.dispose();
      guest.dispose();
      hostGame.dispose();
      guestGame.dispose();

      // Round 2: same seats, a fresh log, nobody thinks it's over.
      final round2 = await backend.startMatch(next.code);
      expect(round2.round, 2);
      final g2 = fastLudo(round2);
      final h2 = syncFor(backend, round2, 'host', LudoMatchEngine(g2));
      await settle();
      expect(h2.rematched, isFalse);
      expect(h2.appliedCount, 0);
      expect(h2.isCatchingUp, isFalse);
      expect(h2.canRoll, isTrue, reason: "round 2 opens on the host's roll");
      h2.dispose();
      g2.dispose();
    });
  });
}
