import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/game_dock.dart';
import 'home_screen.dart';

/// Per-game "How to play" screen — a scrollable stack of rules cards styled in
/// the app's playful board-game look. Reachable from the player-setup screen's
/// app-bar help action. Rules content mirrors the actual game engines
/// (`ludo_game.dart` / `snake_ladder_game.dart`).
class HowToPlayScreen extends StatelessWidget {
  final GameType gameType;

  const HowToPlayScreen({super.key, required this.gameType});

  bool get _isLudo => gameType == GameType.ludo;
  Color get _accent => _isLudo ? AppColors.primary : AppColors.playerGreen;
  String get _gameName => _isLudo ? 'Ludo' : 'Snakes & Ladders';

  String get _objective => _isLudo
      ? 'Race all four of your tokens from your yard, around the board, '
          'and safely into your home before anyone else.'
      : 'Travel from square 1 all the way to square 100 before your '
          'opponents — riding ladders up and dodging snakes.';

  List<_Rule> get _rules => _isLudo ? _ludoRules : _snakeLadderRules;

  static const _ludoRules = [
    _Rule(
      icon: Icons.exit_to_app_rounded,
      title: 'Leave the yard with a 6',
      body: 'Each player has four tokens that start in their yard. Roll a 6 '
          'to move one out onto your start cell. No 6, no exit.',
    ),
    _Rule(
      icon: Icons.casino_rounded,
      title: 'A 6 rolls again',
      body: 'Rolling a 6 earns you an extra roll — however many 6s you '
          'roll in a row, you keep going.',
    ),
    _Rule(
      icon: Icons.route_rounded,
      title: 'Move around the track',
      body: 'Move a token forward by the number you rolled, following the '
          'shared path toward your own home column.',
    ),
    _Rule(
      icon: Icons.bolt_rounded,
      title: 'Capture to send home',
      body: "Land exactly on an opponent's token to send it back to its "
          'yard — and take an extra roll as a reward.',
    ),
    _Rule(
      icon: Icons.star_rounded,
      title: 'Safe cells protect',
      body: 'Tokens resting on a starred safe cell cannot be captured. '
          'Use them to shelter from chasing opponents.',
    ),
    _Rule(
      icon: Icons.flag_rounded,
      title: 'Enter home exactly',
      body: 'A token needs the exact roll to step into home. Overshoot and '
          'it stays where it is until you roll the right number. Getting a '
          'token home earns you an extra roll.',
    ),
  ];

  static const _snakeLadderRules = [
    _Rule(
      icon: Icons.casino_rounded,
      title: 'Roll and move',
      body: 'On your turn, roll the die and advance your token that many '
          'squares along the board.',
    ),
    _Rule(
      icon: Icons.trending_up_rounded,
      title: 'Climb the ladders',
      body: "Land on the foot of a ladder and climb straight up to its top "
          '— a shortcut toward 100.',
    ),
    _Rule(
      icon: Icons.trending_down_rounded,
      title: 'Beware the snakes',
      body: "Land on a snake's head and slide all the way down to its tail. "
          'Bad luck!',
    ),
    _Rule(
      icon: Icons.replay_rounded,
      title: 'A 6 rolls again',
      body: 'Rolling a 6 grants you an extra turn — keep the momentum going.',
    ),
    _Rule(
      icon: Icons.flag_rounded,
      title: 'Land exactly on 100',
      body: 'You must land exactly on square 100 to win. Overshoot and you '
          "don't move — try again on your next turn.",
    ),
  ];

  String get _winLine => _isLudo
      ? 'The first player to bring all four tokens home wins the game.'
      : 'The first player to reach square 100 wins the game.';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('How to play')),
      body: PaperBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _Header(name: _gameName, objective: _objective, accent: _accent),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  'The rules',
                  style: AppTextStyles.title.copyWith(
                    fontSize: 15,
                    color: context.palette.inkSoft,
                  ),
                ),
              ),
              for (int i = 0; i < _rules.length; i++) ...[
                _RuleCard(rule: _rules[i], accent: _accent),
                if (i != _rules.length - 1) const SizedBox(height: 12),
              ],
              const SizedBox(height: 24),
              _WinCard(text: _winLine, accent: _accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single rule: an icon, a short title, and one paragraph of explanation.
class _Rule {
  final IconData icon;
  final String title;
  final String body;

  const _Rule({required this.icon, required this.title, required this.body});
}

/// The hero at the top: game name + one-line objective on a tinted card.
class _Header extends StatelessWidget {
  final String name;
  final String objective;
  final Color accent;

  const _Header({
    required this.name,
    required this.objective,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.emoji_events_rounded,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.title
                      .copyWith(fontSize: 22, color: context.palette.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Goal',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            objective,
            style: AppTextStyles.body.copyWith(color: context.palette.ink),
          ),
        ],
      ),
    );
  }
}

/// One rules row rendered as a surface card: accent icon tile + title + body.
class _RuleCard extends StatelessWidget {
  final _Rule rule;
  final Color accent;

  const _RuleCard({required this.rule, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(rule.icon, color: accent, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rule.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.palette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  rule.body,
                  style: AppTextStyles.body
                      .copyWith(color: context.palette.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The closing "how to win" banner, filled in the game accent.
class _WinCard extends StatelessWidget {
  final String text;
  final Color accent;

  const _WinCard({required this.text, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, Color.alphaBlend(Colors.black26, accent)],
        ),
        borderRadius: AppRadii.cardRadius,
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'How to win',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
