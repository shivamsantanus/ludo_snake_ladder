import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../models/player.dart';
import '../player_colors.dart' as colors;

/// Where an online room is in its lifecycle: [waiting] while players gather in
/// the lobby, [inProgress] once the host starts the match, [finished] when it
/// ends (kept rather than deleted so a rematch can reuse the same room).
enum RoomStatus { waiting, inProgress, finished }

/// One seat in an online room — a human on some device, or a bot the host
/// added to fill the table.
///
/// Seats are kept **contiguous** (indices 0..n-1), exactly like the local
/// player-setup screen's seats, so a seat's [index] is also its position in
/// the engine's player list and therefore its [playerId] ('p0'..'p3'). A seat
/// leaving reindexes the rest rather than leaving a hole (see
/// [Room.withoutSeat]) — that keeps everything downstream of the lobby unable
/// to tell whether a match came from a room or from local hotseat setup.
@immutable
class RoomSeat {
  final int index;
  final String name;

  /// ARGB int — the same wire form `Player.toJson` uses for a colour, so a
  /// seat and a saved player serialize identically.
  final int colorValue;

  /// A seat the computer plays. Has no [occupantUid]: a bot owns no device,
  /// so the **host** resolves its turns (see `NetworkSession`).
  final bool isBot;

  /// The device (auth uid) holding this seat; null for a bot.
  final String? occupantUid;

  const RoomSeat({
    required this.index,
    required this.name,
    required this.colorValue,
    this.isBot = false,
    this.occupantUid,
  });

  /// The id this seat carries in the running engine. Matches the local setup
  /// screen's 'p0'..'p3' convention.
  String get playerId => 'p$index';

  Color get color => Color(colorValue);

  Player toPlayer() =>
      Player(id: playerId, name: name, color: color, isBot: isBot);

  /// Note: [occupantUid] can be set but not cleared here — a seat never loses
  /// its occupant while staying in the room, it's removed outright instead.
  RoomSeat copyWith({
    int? index,
    String? name,
    int? colorValue,
    bool? isBot,
    String? occupantUid,
  }) =>
      RoomSeat(
        index: index ?? this.index,
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
        isBot: isBot ?? this.isBot,
        occupantUid: occupantUid ?? this.occupantUid,
      );

  Map<String, dynamic> toJson() => {
        'index': index,
        'name': name,
        'color': colorValue,
        'isBot': isBot,
        'occupantUid': occupantUid,
      };

  factory RoomSeat.fromJson(Map<String, dynamic> json) => RoomSeat(
        index: json['index'] as int,
        name: json['name'] as String,
        colorValue: json['color'] as int,
        isBot: json['isBot'] as bool? ?? false,
        occupantUid: json['occupantUid'] as String?,
      );
}

/// A room full of players waiting to start (or playing) one online match.
///
/// This is the shared state every device in the room sees — the wire format
/// the backend syncs. It is **pure data**: all the mutators below return a new
/// [Room] rather than editing in place, so a backend can validate a proposed
/// next-state before committing it (which is exactly what host-authoritative
/// play needs).
@immutable
class Room {
  static const int maxSeats = 4;
  static const int minSeats = 2;

  /// The short code players share to join — see [RoomCode].
  final String code;

  /// `GameStorage.ludo` or `GameStorage.snakeLadder` — the same constants the
  /// local save envelope uses, so a room and a save name games identically.
  final String gameType;

  /// The device that created the room. Host-authoritative play makes this the
  /// device that owns the real engine and resolves bot seats.
  final String hostUid;

  final RoomStatus status;
  final List<RoomSeat> seats;

  /// Shared randomness fixed when the host starts the match, so anything a
  /// game randomises up front (the Snakes & Ladders board) comes out identical
  /// on every device. Null until the match starts. Rolls are NOT derived from
  /// it — the host rolls live and broadcasts each result.
  final int? matchSeed;

  /// Which match this room is on: 1 for the first, +1 for each rematch (F5).
  /// A match screen knows the round it started in, so a new round tells it
  /// to go back to the room.
  final int round;

  /// Who won the round before this one, for the room's "Round 2" banner.
  /// Null in round 1, or when the last round had no winner.
  final String? lastWinner;

  const Room({
    required this.code,
    required this.gameType,
    required this.hostUid,
    required this.status,
    required this.seats,
    this.matchSeed,
    this.round = 1,
    this.lastWinner,
  });

  /// The four player colours a seat may take, as ARGB ints (the same palette
  /// the local setup screen offers).
  static List<int> get palette =>
      AppColors.players.map((c) => c.toARGB32()).toList();

  bool isHost(String uid) => uid == hostUid;

  RoomSeat? seatOf(String uid) {
    for (final s in seats) {
      if (s.occupantUid == uid) return s;
    }
    return null;
  }

  bool get isFull => seats.length >= maxSeats;

  /// A match needs at least two seats. (Bots count — one human plus a bot is
  /// a legitimate game.)
  bool get canStart => seats.length >= minSeats;

  /// The roster to hand the engine when the match starts.
  List<Player> get players => seats.map((s) => s.toPlayer()).toList();

  /// Which device holds each human seat, as engine player id → uid. The host
  /// checks a guest's turn request against this.
  Map<String, String> get seatOwners => {
        for (final s in seats)
          if (s.occupantUid != null) s.playerId: s.occupantUid!,
      };

  /// Seats with no device of their own. The host resolves these turns.
  Set<String> get botPlayerIds =>
      seats.where((s) => s.isBot).map((s) => s.playerId).toSet();

  /// The first palette colour no seat has taken, for auto-assigning a colour
  /// when someone joins. Falls back to the first colour if all are somehow
  /// taken (can't happen while [maxSeats] == palette length, but a corrupt
  /// remote payload shouldn't throw).
  int get nextFreeColorValue {
    final taken = seats.map((s) => s.colorValue).toSet();
    return palette.firstWhere(
      (c) => !taken.contains(c),
      orElse: () => palette.first,
    );
  }

  /// Append a seat, giving it the next index and the next free colour.
  /// Returns null if the room is already full.
  Room? withSeat({
    required String name,
    bool isBot = false,
    String? occupantUid,
  }) {
    if (isFull) return null;
    final seat = RoomSeat(
      index: seats.length,
      name: name,
      colorValue: nextFreeColorValue,
      isBot: isBot,
      occupantUid: occupantUid,
    );
    return copyWith(seats: [...seats, seat]);
  }

  /// Drop a seat and close the gap, so indices (and therefore player ids)
  /// stay contiguous.
  Room withoutSeat(int index) {
    final remaining = [...seats]..removeWhere((s) => s.index == index);
    return copyWith(seats: _reindexed(remaining));
  }

  /// Give seat [index] the colour its player picked. Nobody else's changes:
  /// a colour is paint, not a seat, so two seats may hold the same one (F18).
  /// Each device then shows its own player in their pick and moves a
  /// clashing seat to a free colour, on that device only (see
  /// `resolvePlayerColors`).
  Room withSeatColor(int index, int colorValue) => copyWith(
        seats: [
          for (final s in seats)
            if (s.index == index) s.copyWith(colorValue: colorValue) else s,
        ],
      );

  /// The roster as [uid]'s device shows it: that player in their own pick,
  /// every seat a different colour.
  List<Player> playersAsSeenBy(String? uid) => colors.playersAsSeenBy(
      players, uid == null ? null : seatOf(uid)?.playerId);

  Room withStatus(RoomStatus next) => copyWith(status: next);

  /// The room as the host starts it: in progress, with the shared [seed].
  Room started(int seed) =>
      copyWith(status: RoomStatus.inProgress, matchSeed: seed);

  /// The room as the host calls a rematch (F5): back to [RoomStatus.waiting]
  /// for the next round, same code, seats and bots, no seed until the host
  /// starts again. [winner] is the round just played's winner, if any.
  Room rematched({String? winner}) => Room(
        code: code,
        gameType: gameType,
        hostUid: hostUid,
        status: RoomStatus.waiting,
        seats: seats,
        round: round + 1,
        lastWinner: winner,
      );

  /// Largest seed handed out — fits a 32-bit int, which both `Random(seed)`
  /// and a Realtime Database number hold exactly.
  static const int maxSeed = 0x7fffffff;

  static List<RoomSeat> _reindexed(List<RoomSeat> seats) => [
        for (var i = 0; i < seats.length; i++) seats[i].copyWith(index: i),
      ];

  Room copyWith({
    String? code,
    String? gameType,
    String? hostUid,
    RoomStatus? status,
    List<RoomSeat>? seats,
    int? matchSeed,
  }) =>
      Room(
        code: code ?? this.code,
        gameType: gameType ?? this.gameType,
        hostUid: hostUid ?? this.hostUid,
        status: status ?? this.status,
        seats: seats ?? this.seats,
        matchSeed: matchSeed ?? this.matchSeed,
        round: round,
        lastWinner: lastWinner,
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'gameType': gameType,
        'hostUid': hostUid,
        'status': status.name,
        'seats': seats.map((s) => s.toJson()).toList(),
        if (matchSeed != null) 'matchSeed': matchSeed,
        // Round 1 writes neither, so a room from an older build reads the same.
        if (round != 1) 'round': round,
        if (lastWinner != null) 'lastWinner': lastWinner,
      };

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        code: json['code'] as String,
        gameType: json['gameType'] as String,
        hostUid: json['hostUid'] as String,
        status: RoomStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => RoomStatus.waiting,
        ),
        seats: ((json['seats'] as List?) ?? const [])
            .map((e) => RoomSeat.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        matchSeed: json['matchSeed'] as int?,
        round: (json['round'] as int?) ?? 1,
        lastWinner: json['lastWinner'] as String?,
      );
}

/// The short code players type to join a room.
class RoomCode {
  RoomCode._();

  /// Deliberately excludes O/0 and I/1 — a code gets read aloud across a room
  /// or copied off a screenshot, and those pairs are what people get wrong.
  static const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const int length = 5;

  static String generate(Random random) => List.generate(
        length,
        (_) => alphabet[random.nextInt(alphabet.length)],
      ).join();

  /// Tidy up what a player typed: case and stray spaces shouldn't decide
  /// whether they get into the room.
  static String normalize(String input) =>
      input.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

  static bool isValid(String input) {
    final code = normalize(input);
    return code.length == length && code.split('').every(alphabet.contains);
  }
}
