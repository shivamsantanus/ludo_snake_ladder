import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/network_session.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';

/// Host in seat 0, a remote human in seat 1, a bot in seat 2.
Room _room() {
  var room = const Room(
    code: 'ABCDE',
    gameType: GameStorage.ludo,
    hostUid: 'host',
    status: RoomStatus.waiting,
    seats: [],
  ).withSeat(name: 'Host', occupantUid: 'host')!;
  room = room.withSeat(name: 'Bob', occupantUid: 'guest')!;
  room = room.withSeat(name: 'Bot 3', isBot: true)!;
  return room;
}

void main() {
  group('NetworkSession.forUid', () {
    test('builds the session for the seat a device holds', () {
      final session = NetworkSession.forUid(_room(), 'guest')!;
      expect(session.localPlayerId, 'p1');
      expect(session.isHost, isFalse);
      expect(session.botPlayerIds, {'p2'});
    });

    test('returns null for a device with no seat (not in this match)', () {
      expect(NetworkSession.forUid(_room(), 'stranger'), isNull);
    });
  });

  group('a guest device', () {
    final session = NetworkSession.forUid(_room(), 'guest')!;

    test('may act only on its own seat', () {
      expect(session.isMyTurn('p1'), isTrue);
      expect(session.isMyTurn('p0'), isFalse);
    });

    test('may NOT act on a bot seat — the host drives bots', () {
      expect(session.isMyTurn('p2'), isFalse);
    });
  });

  group('the host device', () {
    final session = NetworkSession.forUid(_room(), 'host')!;

    test('may act on its own seat', () {
      expect(session.isMyTurn('p0'), isTrue);
    });

    test('may act on bot seats, which have no device of their own', () {
      expect(session.isMyTurn('p2'), isTrue);
    });

    test("may NOT act on another human's seat", () {
      expect(session.isMyTurn('p1'), isFalse);
    });
  });

  test('exactly one device claims any given turn', () {
    final room = _room();
    final host = NetworkSession.forUid(room, 'host')!;
    final guest = NetworkSession.forUid(room, 'guest')!;

    for (final seat in room.seats) {
      final claims = [host, guest]
          .where((s) => s.isMyTurn(seat.playerId))
          .length;
      expect(claims, 1,
          reason: 'seat ${seat.playerId} must be driven by exactly one device');
    }
  });
}
