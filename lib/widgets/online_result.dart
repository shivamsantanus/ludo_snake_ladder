import 'package:flutter/material.dart';

import '../core/online/match_sync.dart';
import '../core/online/online_match.dart';

/// What an online match's result view offers (F5, rematch keeps the room).
///
/// The host gets **Rematch**, which takes every phone back to the same room
/// for the next round, and **Close room**. A guest waits for the host's call
/// or **Leave room**s, which gives up its seat now that the match is over.
@immutable
class OnlineResult {
  final bool isHost;
  final String? rematchNote;
  final String? waitingText;
  final bool waitingSpinner;
  final String backLabel;
  final IconData backIcon;

  /// Whether the host may call the rematch now (the room is still there).
  final bool canRematch;

  const OnlineResult._({
    required this.isHost,
    required this.backLabel,
    this.rematchNote,
    this.waitingText,
    this.waitingSpinner = true,
    this.canRematch = false,
  }) : backIcon = Icons.logout_rounded;

  factory OnlineResult.of(OnlineMatch online, MatchSync sync) {
    final room = online.room;
    final hostName = room.seats.isEmpty ? 'the host' : room.seats.first.name;
    if (online.session.isHost) {
      return OnlineResult._(
        isHost: true,
        canRematch: !sync.roomClosed,
        rematchNote: 'Everyone goes back to room ${room.code}',
        backLabel: 'Close room',
      );
    }
    if (sync.roomClosed) {
      return OnlineResult._(
        isHost: false,
        waitingText: '$hostName closed the room.',
        waitingSpinner: false,
        backLabel: 'Back to menu',
      );
    }
    if (sync.hostLeft) {
      return const OnlineResult._(
        isHost: false,
        waitingText: 'The host left.',
        waitingSpinner: false,
        backLabel: 'Back to menu',
      );
    }
    return OnlineResult._(
      isHost: false,
      waitingText: 'Waiting for $hostName to call a rematch…',
      backLabel: 'Leave room',
    );
  }
}

/// The host's Rematch tap: ask the backend once (a second tap while the
/// first is out is ignored), and say so if it fails. Every screen, the host's
/// included, goes back to the room when [MatchSync.rematched] turns true.
class RematchCaller {
  bool _busy = false;

  Future<void> call(BuildContext context, OnlineMatch online,
      {String? winner}) async {
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await online.backend.rematch(online.room.code, winner: winner);
    } catch (e) {
      debugPrint('Rematch failed: $e');
      messenger?.showSnackBar(const SnackBar(
          content: Text("Couldn't start the rematch. Try again.")));
    } finally {
      _busy = false;
    }
  }
}
