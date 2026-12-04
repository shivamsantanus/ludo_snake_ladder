import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/match_sync.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/network_session.dart';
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
    {int bots = 0}) async {
  final backend = MemoryOnlineBackend(random: Random(7));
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

LudoGame fastLudo(Room room) => LudoGame(room.players)
  ..rollRevealDelay = Duration.zero
  ..stepDelay = Duration.zero
  ..captureStepDelay = Duration.zero
  ..noMoveLinger = Duration.zero;

SnakeLadderGame fastSnl(Room room) =>
    SnakeLadderGame(room.players, rng: Random(room.matchSeed))
      ..diceSettle = Duration.zero
      ..stepDelay = Duration.zero
      ..slidePerCell = Duration.zero
      ..noMoveLinger = Duration.zero;

MatchSync syncFor(
  MemoryOnlineBackend backend,
  Room room,
  String uid,
  MatchEngine engine, {
  int seed = 1,
}) =>
    MatchSync(
      backend: backend,
      code: room.code,
      session: NetworkSession.forUid(room, uid)!,
      engine: engine,
      localUid: uid,
      seatOwners: room.seatOwners,
      dice: Dice(seed: seed),
      // Tests pick tokens explicitly; keep the idle timers out of the way.
      humanAutoPick: const Duration(hours: 1),
      botAutoPick: Duration.zero,
    )..start();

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
}
