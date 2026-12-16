import 'package:flutter/material.dart';

import '../core/models/player.dart';
import '../games/ludo/ludo_screen.dart';
import '../games/snake_and_ladder/snake_ladder_screen.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'how_to_play_screen.dart';

class PlayerSetupScreen extends StatefulWidget {
  final GameType gameType;

  const PlayerSetupScreen({super.key, required this.gameType});

  @override
  State<PlayerSetupScreen> createState() => _PlayerSetupScreenState();
}

class _PlayerSetupScreenState extends State<PlayerSetupScreen> {
  static const int _maxPlayers = 4;
  int playerCount = 2;
  late final List<TextEditingController> controllers;

  /// Which seats are played by the computer. Defaults to all human; a seat is
  /// flipped via the per-row Human/Bot toggle.
  late final List<bool> isBot;

  /// How well the bots play (F4): one level for every bot seat (user's pick
  /// from the mockups). Ludo only, as S&L has no choice for a bot to make.
  BotLevel botLevel = BotLevel.normal;

  /// Whether the "Bot level" switch shows: Ludo, with a bot among the seats
  /// in play.
  bool get _showBotLevel =>
      _isLudo && isBot.take(playerCount).any((bot) => bot);

  /// Per-seat colour, independently swappable regardless of [playerCount] —
  /// starts as the same red/green/amber/blue default order as before.
  late List<Color> seatColors;

  bool get _isLudo => widget.gameType == GameType.ludo;
  Color get _accent => _isLudo ? AppColors.primary : AppColors.playerGreen;
  String get _gameName => _isLudo ? 'Ludo' : 'Snakes & Ladders';

  String _defaultHumanName(int i) => 'Player ${i + 1}';
  String _defaultBotName(int i) => 'Bot ${i + 1}';

  @override
  void initState() {
    super.initState();
    controllers = List.generate(
      _maxPlayers,
      (i) => TextEditingController(text: _defaultHumanName(i)),
    );
    isBot = List.filled(_maxPlayers, false);
    seatColors = List.of(AppColors.players);
  }

  @override
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// Flip a seat between human and bot. Swaps the still-default name across
  /// ("Player N" ↔ "Bot N") but leaves a name the user has customised alone.
  void _setBot(int i, bool bot) {
    setState(() {
      isBot[i] = bot;
      final text = controllers[i].text.trim();
      if (bot && (text.isEmpty || text == _defaultHumanName(i))) {
        controllers[i].text = _defaultBotName(i);
      } else if (!bot && (text.isEmpty || text == _defaultBotName(i))) {
        controllers[i].text = _defaultHumanName(i);
      }
    });
  }

  /// Assign [color] to seat [i]. If another seat already holds it, the two
  /// seats simply swap colours so every colour stays picked by exactly one
  /// seat, however many players are in the game.
  void _setColor(int i, Color color) {
    setState(() {
      final j = seatColors.indexOf(color);
      if (j != -1 && j != i) {
        final tmp = seatColors[i];
        seatColors[i] = seatColors[j];
        seatColors[j] = tmp;
      }
    });
  }

  void _start() {
    final players = List.generate(
      playerCount,
      (i) => Player(
        id: 'p$i',
        name: controllers[i].text.trim().isEmpty
            ? (isBot[i] ? _defaultBotName(i) : _defaultHumanName(i))
            : controllers[i].text.trim(),
        color: seatColors[i],
        isBot: isBot[i],
        botLevel: botLevel,
      ),
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _isLudo
            ? LudoScreen(players: players)
            : SnakeLadderScreen(players: players),
      ),
    );
  }

  void _openHowToPlay() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HowToPlayScreen(gameType: widget.gameType),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Set up players'),
        actions: [
          IconButton(
            onPressed: _openHowToPlay,
            icon: const Icon(Icons.help_outline_rounded),
            tooltip: 'How to play',
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.palette.paper, context.palette.paperDeep],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  children: [
                    _GameChip(name: _gameName, accent: _accent),
                    const SizedBox(height: 28),
                    Text('How many players?',
                        style: AppTextStyles.title.copyWith(
                            fontSize: 18, color: context.palette.ink)),
                    const SizedBox(height: 12),
                    _CountSelector(
                      count: playerCount,
                      max: _maxPlayers,
                      accent: _accent,
                      onChanged: (v) => setState(() => playerCount = v),
                    ),
                    const SizedBox(height: 28),
                    Text('Names',
                        style: AppTextStyles.title.copyWith(
                            fontSize: 18, color: context.palette.ink)),
                    const SizedBox(height: 12),
                    ...List.generate(playerCount, (i) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _PlayerNameCard(
                          index: i,
                          color: seatColors[i],
                          accent: _accent,
                          controller: controllers[i],
                          isBot: isBot[i],
                          onBotChanged: (bot) => _setBot(i, bot),
                          onColorChanged: (color) => _setColor(i, color),
                        ),
                      );
                    }),
                    if (_showBotLevel) ...[
                      const SizedBox(height: 16),
                      Text('Bot level',
                          style: AppTextStyles.title.copyWith(
                              fontSize: 18, color: context.palette.ink)),
                      const SizedBox(height: 12),
                      _BotLevelSelector(
                        level: botLevel,
                        accent: _accent,
                        onChanged: (v) => setState(() => botLevel = v),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: _start,
                    style: ElevatedButton.styleFrom(backgroundColor: _accent),
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: Text('Start $_gameName'),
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

/// A pill showing which game is being set up.
class _GameChip extends StatelessWidget {
  final String name;
  final Color accent;

  const _GameChip({required this.name, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: AppRadii.buttonRadius,
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.casino_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(
                name,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tactile 2 / 3 / 4 segmented selector.
class _CountSelector extends StatelessWidget {
  final int count;
  final int max;
  final Color accent;
  final ValueChanged<int> onChanged;

  const _CountSelector({
    required this.count,
    required this.max,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
      ),
      child: Row(
        children: [
          for (int n = 2; n <= max; n++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: n == count ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.card - 8),
                    boxShadow: n == count
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color:
                          n == count ? Colors.white : context.palette.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Easy / Normal / Hard for the bots, in the Human/Bot toggle's style.
class _BotLevelSelector extends StatelessWidget {
  final BotLevel level;
  final Color accent;
  final ValueChanged<BotLevel> onChanged;

  const _BotLevelSelector({
    required this.level,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.palette.paperDeep,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.palette.surfaceLine),
      ),
      child: Row(
        children: [
          for (final l in BotLevel.values)
            Expanded(
              child: GestureDetector(
                key: ValueKey('bot-level-${l.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: l == level ? null : () => onChanged(l),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: l == level ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l.label,
                    style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: l == level
                          ? Colors.white
                          : context.palette.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One player row: a coloured token avatar (a robot glyph when the seat is a
/// bot), an inline name field, and a Human/Bot toggle.
class _PlayerNameCard extends StatelessWidget {
  final int index;
  final Color color;
  final Color accent;
  final TextEditingController controller;
  final bool isBot;
  final ValueChanged<bool> onBotChanged;
  final ValueChanged<Color> onColorChanged;

  const _PlayerNameCard({
    required this.index,
    required this.color,
    required this.accent,
    required this.controller,
    required this.isBot,
    required this.onBotChanged,
    required this.onColorChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: isBot
                    ? const Icon(Icons.smart_toy_rounded,
                        color: Colors.white, size: 22)
                    : Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(
                    color: context.palette.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: isBot ? _defaultBotHint : 'Player ${index + 1}',
                    hintStyle: TextStyle(color: context.palette.inkSoft),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _HumanBotToggle(
                isBot: isBot,
                accent: accent,
                onChanged: onBotChanged,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ColorSwatchRow(selected: color, onSelected: onColorChanged),
        ],
      ),
    );
  }

  String get _defaultBotHint => 'Bot ${index + 1}';
}

/// A row of small tappable dots, one per available player colour. The
/// currently assigned colour is ringed + shows a check; tapping another dot
/// hands this seat that colour (the parent swaps it with whichever seat held
/// it, so every colour always stays assigned to exactly one seat).
class _ColorSwatchRow extends StatelessWidget {
  final Color selected;
  final ValueChanged<Color> onSelected;

  const _ColorSwatchRow({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final c in AppColors.players)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GestureDetector(
              onTap: () => onSelected(c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c == selected
                        ? context.palette.ink
                        : Colors.white,
                    width: c == selected ? 2 : 1.5,
                  ),
                  boxShadow: c == selected
                      ? [
                          BoxShadow(
                            color: c.withValues(alpha: 0.5),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: c == selected
                    ? const Icon(Icons.check_rounded,
                        color: Colors.white, size: 15)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// A compact two-segment switch: a person icon (human) and a robot icon (bot).
/// The selected side fills with the game [accent].
class _HumanBotToggle extends StatelessWidget {
  final bool isBot;
  final Color accent;
  final ValueChanged<bool> onChanged;

  const _HumanBotToggle({
    required this.isBot,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.palette.paperDeep,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.palette.surfaceLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(context,
              icon: Icons.person_rounded, selected: !isBot, bot: false),
          _segment(context,
              icon: Icons.smart_toy_rounded, selected: isBot, bot: true),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context,
      {required IconData icon, required bool selected, required bool bot}) {
    return GestureDetector(
      onTap: selected ? null : () => onChanged(bot),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected ? Colors.white : context.palette.inkSoft,
        ),
      ),
    );
  }
}
