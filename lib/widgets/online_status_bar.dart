import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One-line pill above an online board saying what the match is waiting on
/// ("Waiting for Gus…", "Gus is away — playing for them", "Catching up…").
/// Collapses to nothing when there's nothing to say, so the board doesn't
/// jump around more than it must.
class OnlineStatusBar extends StatelessWidget {
  final String? text;

  /// Shown under the status in red when the backend reported a problem.
  final String? error;

  const OnlineStatusBar({super.key, required this.text, this.error});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final message = error ?? text;
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                key: const ValueKey('online-status'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: (error != null ? AppColors.playerRed : palette.ink)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      error != null
                          ? Icons.wifi_off_rounded
                          : Icons.wifi_tethering_rounded,
                      size: 16,
                      color: error != null
                          ? AppColors.playerRed
                          : palette.inkSoft,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        message,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 13,
                          color: error != null
                              ? AppColors.playerRed
                              : palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Replaces an online board when the host has closed the room — a clear end
/// instead of a board that silently stops moving.
class RoomClosedView extends StatelessWidget {
  final VoidCallback onBack;

  const RoomClosedView({super.key, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off_rounded, size: 48, color: palette.inkSoft),
            const SizedBox(height: 14),
            Text('The match has ended',
                style: AppTextStyles.title
                    .copyWith(fontSize: 20, color: palette.ink)),
            const SizedBox(height: 6),
            Text(
              'The host closed the room, so this game can’t continue.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body
                  .copyWith(fontSize: 14, color: palette.inkSoft),
            ),
            const SizedBox(height: 22),
            ElevatedButton(onPressed: onBack, child: const Text('Back')),
          ],
        ),
      ),
    );
  }
}
