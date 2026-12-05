import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Confirmation shown when a player tries to leave a game that is still in
/// progress (AppBar back button or the Android system/predictive back gesture).
/// Guards against a mis-tap abandoning the match. Returns `true` if the player
/// confirms they want to quit, `false`/`null` if they choose to keep playing.
///
/// [accent] tints the "Quit" action with the current game's colour so the
/// dialog feels part of the match it's interrupting.
///
/// [resumable] is true for a local match: it stays in the resume slot after
/// Quit, so the copy says where to pick it back up instead of claiming the
/// game is lost (it isn't, since persistence landed).
Future<bool> confirmExitGame(
  BuildContext context, {
  required Color accent,
  bool resumable = false,
}) async {
  final palette = context.palette;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return AlertDialog(
        backgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        title: Row(
          children: [
            Icon(Icons.exit_to_app_rounded, color: accent),
            const SizedBox(width: 10),
            const Expanded(child: Text('Leave the game?')),
          ],
        ),
        content: Text(
          resumable
              ? 'This match is still in progress. You can pick it up again '
                  'from "Resume game" on the home screen.'
              : 'This match is still in progress. If you go back now your '
                  'current game will be lost.',
          style: AppTextStyles.body.copyWith(color: palette.inkSoft),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: palette.ink),
            child: const Text('Keep playing'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: accent),
            child: const Text('Quit'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
