import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'pause_snake.dart';

/// Whose turn it is, for [PauseCard]'s second line.
typedef PausedTurn = ({String name, Color color});

/// The paused view's route (F20): [PauseCard] over the dimmed game, for LOCAL
/// matches only (online, the other seats keep playing). Pops `true` for "Quit
/// to home"; anything else (Resume, system back, the match ending underneath
/// and the screen removing it) is null. A tap outside does nothing, so a
/// paused match can't restart by accident. A snake keeps the card company
/// ([PauseSnake]).
///
/// [anchor] is the game screen's context: the card keeps that screen's look
/// (a game theme's chrome, a dark backdrop's panels). [game] and [turn] keep
/// the turn line right when a move under way ends after the pause began.
Route<bool> pauseRoute(
  BuildContext anchor, {
  required Listenable game,
  required PausedTurn Function() turn,
  required VoidCallback onHelp,
}) {
  final navigator = Navigator.of(anchor);
  final snake = PauseSnake.deal(); // one for the whole pause
  final themes = InheritedTheme.capture(from: anchor, to: navigator.context);
  return RawDialogRoute<bool>(
    barrierDismissible: false,
    barrierLabel: 'Paused',
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, __) => themes.wrap(
      SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            clipBehavior: Clip.none, // the snake roams outside the card
            child: PauseSnakeBehind(
              snake: snake,
              child: ListenableBuilder(
                listenable: game,
                builder: (context, _) => PauseCard(
                  turn: turn(),
                  onResume: () => Navigator.of(context).pop(),
                  onHelp: onHelp,
                  onQuit: () => Navigator.of(context).pop(true),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// The card itself: Paused · whose turn · Resume · How to play · Quit to home
/// (user's pick A from `tool/screenshots/mockup_f20_test.dart`).
class PauseCard extends StatelessWidget {
  static const double width = 290;

  final PausedTurn turn;
  final VoidCallback onResume;
  final VoidCallback onHelp;

  /// Leaves for home at once: the match stays in the resume slot, so there is
  /// no second "Leave the game?".
  final VoidCallback onQuit;

  const PauseCard({
    super.key,
    required this.turn,
    required this.onResume,
    required this.onHelp,
    required this.onQuit,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const accent = AppColors.primary;
    const small = Size.fromHeight(46);
    const shape = RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius);
    final label = AppTextStyles.button.copyWith(fontSize: 16);
    return Container(
      key: const ValueKey('pause-card'),
      width: width,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.14),
                  ),
                  child:
                      const Icon(Icons.pause_rounded, color: accent, size: 31),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Paused',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: turn.color),
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      "${turn.name}'s turn",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: palette.inkSoft,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                key: const ValueKey('pause-resume'),
                onPressed: onResume,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: label,
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 22),
                label: const Text('Resume'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('pause-help'),
                onPressed: onHelp,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.ink,
                  minimumSize: small,
                  shape: shape,
                  side: BorderSide(color: palette.surfaceLine, width: 1.5),
                  textStyle: label,
                ),
                icon: const Icon(Icons.help_outline_rounded, size: 21),
                label: const Text('How to play'),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                key: const ValueKey('pause-quit'),
                onPressed: onQuit,
                style: TextButton.styleFrom(
                  foregroundColor: palette.inkSoft,
                  minimumSize: small,
                  shape: shape,
                  textStyle: label,
                ),
                icon: const Icon(Icons.home_rounded, size: 21),
                label: const Text('Quit to home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
