import 'package:flutter/material.dart';

/// A consistent turn / status banner shared by every game screen.
///
/// Shows [text] (e.g. "Alice's turn", "Bob captured a token — roll again",
/// or "Alice wins!") tinted with the relevant player's [accent] color. Set
/// [isWinner] for the end-of-game state, which swaps the color swatch for a
/// trophy and emphasizes the text.
class TurnBanner extends StatelessWidget {
  final String text;
  final Color? accent;
  final bool isWinner;

  const TurnBanner({
    super.key,
    required this.text,
    this.accent,
    this.isWinner = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent ?? theme.colorScheme.primary;
    final textStyle = isWinner
        ? theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)
        : theme.textTheme.titleMedium;

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isWinner)
              Icon(Icons.emoji_events, color: color, size: 28)
            else
              CircleAvatar(backgroundColor: color, radius: 9),
            const SizedBox(width: 10),
            Flexible(
              child: Text(text, style: textStyle, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}
