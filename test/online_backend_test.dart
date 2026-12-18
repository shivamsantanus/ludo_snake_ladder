import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/match_action.dart';
import 'package:ludo_snake_ladder/core/online/memory_online_backend.dart';
import 'package:ludo_snake_ladder/core/online/online_backend.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';

/// One backend instance stands in for several devices: `debugSignInAs` swaps
/// which device is acting against the same shared rooms.
late MemoryOnlineBackend backend;

Future<Room> _hostCreates({String name = 'Host'}) async {
  backend.debugSignInAs('host');
  return backend.createRoom(gameType: GameStorage.ludo, hostName: name);
}

/// Let queued stream events reach their listeners. A broadcast controller
/// delivers asynchronously — same as a real backend would — so a test that
/// cancels the moment it finishes acting would drop the last update.
Future<void> _deliver() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() => backend = MemoryOnlineBackend(random: Random(1)));
  tearDown(() => backend.dispose());

  group('sign in', () {
    test('is anonymous and stable across calls', () async {
      final first = await backend.signIn();
      final second = await backend.signIn();
      expect(first, second);
      expect(backend.currentUid, first);
    });

    test('acting before signing in is refused rather than crashing', () async {
      expect(
        () => backend.createRoom(gameType: GameStorage.ludo, hostName: 'X'),
        throwsA(isA<OnlineException>()),
      );
    });
  });

  group('createRoom', () {
    test('seats the host and leaves the room waiting', () async {
      final room = await _hostCreates();
      expect(room.status, RoomStatus.waiting);
      expect(room.seats.length, 1);
      expect(room.seats.first.name, 'Host');
      expect(room.isHost('host'), isTrue);
      expect(RoomCode.isValid(room.code), isTrue);
    });

    test('gives each room a distinct code', () async {
      final codes = <String>{};
      for (var i = 0; i < 20; i++) {
        backend.debugSignInAs('host$i');
        codes.add((await backend.createRoom(
          gameType: GameStorage.ludo,
          hostName: 'H',
        )).code);
      }
      expect(codes.length, 20);
    });
  });

  group('joinRoom', () {
    test('adds a seat for the joining device', () async {
      final room = await _hostCreates();

      backend.debugSignInAs('guest');
      final joined = await backend.joinRoom(code: room.code, name: 'Bob');

      expect(joined.seats.length, 2);
      expect(joined.seatOf('guest')?.name, 'Bob');
      expect(joined.seatOf('guest')?.playerId, 'p1');
    });

    test('accepts a lowercase / spaced code', () async {
      final room = await _hostCreates();

      backend.debugSignInAs('guest');
      final joined = await backend.joinRoom(
        code: ' ${room.code.toLowerCase()} ',
        name: 'Bob',
      );

      expect(joined.seats.length, 2);
    });

    test('rejoining does not take a second seat', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      final again = await backend.joinRoom(code: room.code, name: 'Bob');

      expect(again.seats.length, 2);
    });

    test('an unknown code is refused', () async {
      backend.debugSignInAs('guest');
      expect(
        () => backend.joinRoom(code: 'ZZZZZ', name: 'Bob'),
        throwsA(isA<OnlineException>()),
      );
    });

    test('a full room is refused', () async {
      final room = await _hostCreates();
      for (var i = 1; i < Room.maxSeats; i++) {
        backend.debugSignInAs('guest$i');
        await backend.joinRoom(code: room.code, name: 'Guest $i');
      }

      backend.debugSignInAs('late');
      expect(
        () => backend.joinRoom(code: room.code, name: 'Late'),
        throwsA(isA<OnlineException>()),
      );
    });

    test('a started match is refused', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');
      backend.debugSignInAs('host');
      await backend.startMatch(room.code);

      backend.debugSignInAs('late');
      expect(
        () => backend.joinRoom(code: room.code, name: 'Late'),
        throwsA(isA<OnlineException>()),
      );
    });
  });

  group('host-only controls', () {
    test('the host can add and remove a bot', () async {
      final room = await _hostCreates();

      final withBot = await backend.addBot(room.code);
      expect(withBot.seats.length, 2);
      expect(withBot.seats[1].isBot, isTrue);

      final without = await backend.removeSeat(room.code, 1);
      expect(without.seats.length, 1);
    });

    test('a guest cannot add a bot', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      expect(
        () => backend.addBot(room.code),
        throwsA(isA<OnlineException>()),
      );
    });

    test("the host's own seat cannot be removed", () async {
      final room = await _hostCreates();
      expect(
        () => backend.removeSeat(room.code, 0),
        throwsA(isA<OnlineException>()),
      );
    });

    test('starting needs two seats', () async {
      final room = await _hostCreates();
      expect(
        () => backend.startMatch(room.code),
        throwsA(isA<OnlineException>()),
      );

      await backend.addBot(room.code);
      final started = await backend.startMatch(room.code);
      expect(started.status, RoomStatus.inProgress);
    });

    test('a guest cannot start the match', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      expect(
        () => backend.startMatch(room.code),
        throwsA(isA<OnlineException>()),
      );
    });
  });

  group('setSeatColor', () {
    test('a player may change their own colour', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      final changed =
          await backend.setSeatColor(room.code, 1, Room.palette[3]);

      expect(changed.seats[1].colorValue, Room.palette[3]);
    });

    test("a player may not change someone else's colour", () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      expect(
        () => backend.setSeatColor(room.code, 0, Room.palette[3]),
        throwsA(isA<OnlineException>()),
      );
    });
  });

  group('leaveRoom', () {
    test('a guest leaving frees their seat', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      await backend.leaveRoom(room.code);

      final after = await backend.watchRoom(room.code).first;
      expect(after!.seats.length, 1);
    });

    test('the host leaving closes the room for everyone', () async {
      final room = await _hostCreates();
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Bob');

      backend.debugSignInAs('host');
      await backend.leaveRoom(room.code);

      expect(await backend.watchRoom(room.code).first, isNull);
    });
  });

  // F5: rematch keeps the room.
  group('finish and rematch', () {
    Future<Room> started() async {
      final room = await _hostCreates(name: 'Hana');
      backend.debugSignInAs('guest');
      await backend.joinRoom(code: room.code, name: 'Gus');
      backend.debugSignInAs('host');
      await backend.addBot(room.code);
      return backend.startMatch(room.code);
    }

    test('mid-match a guest leaving keeps its seat', () async {
      final room = await started();
      backend.debugSignInAs('guest');
      await backend.leaveRoom(room.code);
      expect((await backend.watchRoom(room.code).first)!.seats.length, 3);
    });

    test('only the host marks the match finished', () async {
      final room = await started();
      backend.debugSignInAs('guest');
      await backend.finishMatch(room.code);
      expect((await backend.watchRoom(room.code).first)!.status,
          RoomStatus.inProgress);

      backend.debugSignInAs('host');
      await backend.finishMatch(room.code);
      expect((await backend.watchRoom(room.code).first)!.status,
          RoomStatus.finished);
    });

    test('once finished, a guest leaving frees its seat', () async {
      final room = await started();
      await backend.finishMatch(room.code);
      backend.debugSignInAs('guest');
      await backend.leaveRoom(room.code);

      final after = (await backend.watchRoom(room.code).first)!;
      expect(after.seats.map((s) => s.name), ['Hana', 'Bot 3']);
      expect(after.seats.map((s) => s.index), [0, 1], reason: 'contiguous');
    });

    test('a rematch clears the log and reopens the same room', () async {
      final room = await started();
      await backend.publishAction(room.code,
          const MatchAction(
              seq: 0, playerId: 'p0', type: MatchActionType.roll, value: 4));
      backend.debugSignInAs('guest');
      await backend.sendIntent(
          room.code,
          const MatchIntent(
              uid: 'guest',
              playerId: 'p1',
              type: MatchActionType.roll,
              basedOn: 1));
      backend.debugSignInAs('host');
      await backend.finishMatch(room.code);

      final next = await backend.rematch(room.code, winner: 'Hana');

      expect(next.code, room.code);
      expect(next.status, RoomStatus.waiting);
      expect(next.round, 2);
      expect(next.lastWinner, 'Hana');
      expect(next.seats.length, 3);
      expect(await backend.actionCount(room.code), 0);
      expect(await backend.watchIntents(room.code).isEmpty.timeout(
          const Duration(milliseconds: 50),
          onTimeout: () => true), isTrue);
      // New players may join the next round.
      backend.debugSignInAs('ivy');
      final joined = await backend.joinRoom(code: room.code, name: 'Ivy');
      expect(joined.seats.length, 4);
    });

    test('a guest cannot call a rematch', () async {
      final room = await started();
      backend.debugSignInAs('guest');
      expect(() => backend.rematch(room.code),
          throwsA(isA<OnlineException>()));
    });
  });

  group('watchRoom', () {
    test('seeds the current state, then streams every change', () async {
      final room = await _hostCreates();
      final seen = <int?>[];
      final sub = backend
          .watchRoom(room.code)
          .listen((r) => seen.add(r?.seats.length));

      await backend.addBot(room.code);
      await backend.addBot(room.code);
      await _deliver();
      await sub.cancel();

      expect(seen, [1, 2, 3], reason: 'seed of 1 seat, then each addition');
    });

    test('emits null when the room closes', () async {
      final room = await _hostCreates();
      final seen = <Room?>[];
      final sub = backend.watchRoom(room.code).listen(seen.add);

      await backend.leaveRoom(room.code);
      await _deliver();
      await sub.cancel();

      expect(seen.last, isNull);
    });

    test('a watcher of an unknown room is seeded with null', () async {
      expect(await backend.watchRoom('ZZZZZ').first, isNull);
    });
  });

  test('is not networked, so the lobby can warn about it', () {
    expect(backend.isNetworked, isFalse);
  });
}
