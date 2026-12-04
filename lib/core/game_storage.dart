import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/player.dart';

/// A saved in-progress game: which game it is, who's playing, and the
/// game-specific state blob (see each game's `toJson`/`fromJson`).
///
/// One slot only — starting/resuming any game overwrites the previous save.
class SavedGameEnvelope {
  /// [GameStorage.ludo] or [GameStorage.snakeLadder].
  final String gameType;
  final List<Player> players;
  final Map<String, dynamic> game;

  const SavedGameEnvelope({
    required this.gameType,
    required this.players,
    required this.game,
  });

  Map<String, dynamic> toJson() => {
        'gameType': gameType,
        'players': players.map((p) => p.toJson()).toList(),
        'game': game,
      };

  factory SavedGameEnvelope.fromJson(Map<String, dynamic> json) =>
      SavedGameEnvelope(
        gameType: json['gameType'] as String,
        players: (json['players'] as List)
            .map((e) => Player.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        game: (json['game'] as Map).cast<String, dynamic>(),
      );
}

/// Persists a single in-progress game to local storage so it survives the app
/// being backgrounded or killed. Every method swallows failures (missing
/// plugin in tests, corrupt data, full disk) so persistence can never crash the
/// game — the same defensive stance as `AudioService`.
class GameStorage {
  static const String ludo = 'ludo';
  static const String snakeLadder = 'snl';

  static const String _key = 'saved_game_v1';

  Future<void> save(SavedGameEnvelope envelope) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(envelope.toJson()));
    } catch (e) {
      debugPrint('GameStorage.save failed (ignored): $e');
    }
  }

  /// Returns the saved game, or null if there's none / it can't be read.
  /// Corrupt or outdated saves are dropped so they don't wedge the home screen.
  Future<SavedGameEnvelope?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      return SavedGameEnvelope.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('GameStorage.load failed (ignored): $e');
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('GameStorage.clear failed (ignored): $e');
    }
  }

  // --- Last online room ------------------------------------------------------
  //
  // An online match isn't saved locally (it lives in the room), but the code
  // is remembered so a player whose app was killed can rejoin without hunting
  // for it. Same never-throw stance as the save slot.

  static const String _lastRoomKey = 'last_online_room_v1';

  Future<void> saveLastRoom(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastRoomKey, code);
    } catch (e) {
      debugPrint('GameStorage.saveLastRoom failed (ignored): $e');
    }
  }

  Future<String?> loadLastRoom() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_lastRoomKey);
    } catch (e) {
      debugPrint('GameStorage.loadLastRoom failed (ignored): $e');
      return null;
    }
  }
}
