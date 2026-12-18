import 'dart:math';

import 'package:flutter/material.dart' show Color;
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

  // F5: rematch keeps the room.
  group('Room rounds', () {
    test('a room starts on round 1 and writes no round field', () {
      final room = _room(seats: 2);
      expect(room.round, 1);
      expect(room.lastWinner, isNull);
      expect(room.toJson().containsKey('round'), isFalse);
      expect(room.toJson().containsKey('lastWinner'), isFalse);
      // A room saved by an older build reads as round 1.
      expect(Room.fromJson(room.toJson()).round, 1);
    });

    test('a rematch goes back to waiting on the next round, seats kept', () {
      final played = _room(seats: 3).started(42).withStatus(RoomStatus.finished);
      final next = played.rematched(winner: 'Host');
      expect(next.status, RoomStatus.waiting);
      expect(next.round, 2);
      expect(next.lastWinner, 'Host');
      expect(next.matchSeed, isNull, reason: 'a fresh seed on the next start');
      expect(next.code, played.code);
      expect(next.hostUid, played.hostUid);
      expect(next.seats.map((s) => s.occupantUid),
          played.seats.map((s) => s.occupantUid));
      expect(next.rematched().round, 3);
      expect(next.rematched().lastWinner, isNull);
    });

    test('round and last winner round-trip through JSON and edits', () {
      final room = _room(seats: 2).rematched(winner: 'Player 2');
      final back = Room.fromJson(room.toJson());
      expect(back.round, 2);
      expect(back.lastWinner, 'Player 2');
      // Seat edits in the new round keep them.
      final edited = back.withSeatColor(1, 0xFF000000).started(7);
      expect(edited.round, 2);
      expect(edited.lastWinner, 'Player 2');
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
    test('two seats may pick the same colour (F18): nobody is displaced', () {
      final room = _room(seats: 2);
      final hostColor = room.seats[0].colorValue;

      final same = room.withSeatColor(1, hostColor);

      expect(same.seats[1].colorValue, hostColor);
      expect(same.seats[0].colorValue, hostColor);
    });

    test('each device shows its own player in their pick, the clash moved',
        () {
      // Host (seat 0) and guest (seat 1) both picked the first colour.
      final base = _room(seats: 3);
      final room = base.withSeatColor(1, base.seats[0].colorValue);
      final pick = Color(room.seats[0].colorValue);
      final host = room.seats[0].occupantUid;
      final guest = room.seats[1].occupantUid;

      final onHost = room.playersAsSeenBy(host);
      final onGuest = room.playersAsSeenBy(guest);

      expect(onHost[0].color, pick);
      expect(onHost[1].color, isNot(pick));
      expect(onGuest[1].color, pick);
      expect(onGuest[0].color, isNot(pick));
      for (final seen in [onHost, onGuest]) {
        expect({for (final p in seen) p.color}.length, 3,
            reason: 'every seat a different colour');
        // The third seat's own colour was never in the clash: it keeps it.
        expect(seen[2].color, Color(room.seats[2].colorValue));
      }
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
