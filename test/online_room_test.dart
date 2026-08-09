import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_storage.dart';
import 'package:ludo_snake_ladder/core/online/room.dart';

Room _room({int seats = 1}) {
  var room = const Room(
    code: 'ABCDE',
    gameType: GameStorage.ludo,
    hostUid: 'host',
    status: RoomStatus.waiting,
    seats: [],
  ).withSeat(name: 'Host', occupantUid: 'host')!;
  for (var i = 1; i < seats; i++) {
    room = room.withSeat(name: 'Player ${i + 1}', occupantUid: 'uid$i')!;
  }
  return room;
}

void main() {
  group('RoomSeat', () {
    test('maps to the engine\'s p0..p3 player id convention', () {
      final room = _room(seats: 3);
      expect(room.seats.map((s) => s.playerId), ['p0', 'p1', 'p2']);
    });

    test('converts to a Player carrying its colour and bot flag', () {
      final room = _room().withSeat(name: 'Bot 2', isBot: true)!;
      final players = room.players;
      expect(players[0].id, 'p0');
      expect(players[0].isBot, isFalse);
      expect(players[1].name, 'Bot 2');
      expect(players[1].isBot, isTrue);
      expect(players[1].color.toARGB32(), room.seats[1].colorValue);
    });

    test('round-trips through JSON', () {
      final seat = _room().seats.first;
      final back = RoomSeat.fromJson(seat.toJson());
      expect(back.index, seat.index);
      expect(back.name, seat.name);
      expect(back.colorValue, seat.colorValue);
      expect(back.isBot, seat.isBot);
      expect(back.occupantUid, seat.occupantUid);
    });
  });

  group('Room seating', () {
    test('joining takes the next free colour', () {
      final room = _room(seats: 3);
      final colors = room.seats.map((s) => s.colorValue).toList();
      expect(colors.toSet().length, 3, reason: 'no two seats share a colour');
      expect(colors, Room.palette.take(3).toList());
    });

    test('refuses a fifth seat', () {
      final full = _room(seats: 4);
      expect(full.isFull, isTrue);
      expect(full.withSeat(name: 'Fifth', occupantUid: 'x'), isNull);
    });

    test('removing a middle seat closes the gap so ids stay contiguous', () {
      final room = _room(seats: 4).withoutSeat(1);
      expect(room.seats.map((s) => s.index), [0, 1, 2]);
      expect(room.seats.map((s) => s.playerId), ['p0', 'p1', 'p2']);
      // The seat that had been index 2 shifted down, keeping its identity.
      expect(room.seats[1].occupantUid, 'uid2');
    });

    test('needs two seats to start', () {
      expect(_room().canStart, isFalse);
      expect(_room(seats: 2).canStart, isTrue);
    });

    test('a bot seat counts toward starting but owns no device', () {
      final room = _room().withSeat(name: 'Bot 2', isBot: true)!;
      expect(room.canStart, isTrue);
      expect(room.seats[1].occupantUid, isNull);
      expect(room.botPlayerIds, {'p1'});
    });

    test('seatOf finds the seat a device holds, and nothing for a stranger',
        () {
      final room = _room(seats: 2);
      expect(room.seatOf('host')?.playerId, 'p0');
      expect(room.seatOf('uid1')?.playerId, 'p1');
      expect(room.seatOf('nobody'), isNull);
    });
  });

  group('Room colours', () {
    test('taking a colour another seat holds swaps the two', () {
      final room = _room(seats: 2);
      final hostColor = room.seats[0].colorValue;
      final guestColor = room.seats[1].colorValue;

      final swapped = room.withSeatColor(1, hostColor);

      expect(swapped.seats[1].colorValue, hostColor);
      expect(swapped.seats[0].colorValue, guestColor,
          reason: 'the displaced seat takes the other colour, never none');
    });

    test('taking a free colour leaves every other seat alone', () {
      final room = _room(seats: 2);
      final free = Room.palette[3];

      final changed = room.withSeatColor(1, free);

      expect(changed.seats[1].colorValue, free);
      expect(changed.seats[0].colorValue, room.seats[0].colorValue);
    });
  });

  group('Room JSON', () {
    test('round-trips code, game, host, status and seats', () {
      final room = _room(seats: 2).withStatus(RoomStatus.inProgress);
      final back = Room.fromJson(room.toJson());
      expect(back.code, room.code);
      expect(back.gameType, GameStorage.ludo);
      expect(back.hostUid, 'host');
      expect(back.status, RoomStatus.inProgress);
      expect(back.seats.length, 2);
      expect(back.seats[1].occupantUid, 'uid1');
    });

    test('an unknown status falls back to waiting rather than throwing', () {
      final json = _room().toJson()..['status'] = 'something-new';
      expect(Room.fromJson(json).status, RoomStatus.waiting);
    });
  });

  group('RoomCode', () {
    test('generates codes of the right length from the safe alphabet', () {
      final random = Random(7);
      for (var i = 0; i < 50; i++) {
        final code = RoomCode.generate(random);
        expect(code.length, RoomCode.length);
        expect(code.split('').every(RoomCode.alphabet.contains), isTrue);
      }
    });

    test('excludes the characters people misread', () {
      for (final c in ['O', '0', 'I', '1']) {
        expect(RoomCode.alphabet.contains(c), isFalse, reason: 'excludes $c');
      }
    });

    test('normalizes case and stray whitespace', () {
      expect(RoomCode.normalize('  ab cde '), 'ABCDE');
    });

    test('validates length and alphabet', () {
      expect(RoomCode.isValid('abcde'), isTrue);
      expect(RoomCode.isValid('ABCD'), isFalse, reason: 'too short');
      expect(RoomCode.isValid('ABCD0'), isFalse, reason: '0 is not in the set');
    });
  });
}
