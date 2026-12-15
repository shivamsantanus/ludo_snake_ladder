import 'package:flutter/material.dart';

import '../core/ads_service.dart';
import '../core/audio_service.dart';
import '../core/game_event.dart';
import '../core/settings_controller.dart';
import '../cosmetics/backdrops.dart';
import '../cosmetics/board_theme_preview.dart';
import '../cosmetics/cosmetic_catalog.dart';
import '../cosmetics/dice_styles.dart';
import '../cosmetics/token_previews.dart';
import '../theme/app_theme.dart';
import '../widgets/game_dock.dart';

class SettingsScreen extends StatelessWidget {
  final SettingsController settings;

  const SettingsScreen({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Settings')),
      body: PaperBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  _Section(
                    title: 'Appearance',
                    child: _ThemeModeSelector(
                      mode: settings.themeMode,
                      onChanged: settings.setThemeMode,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Section(
                    title: 'Game theme',
                    child: _BoardThemePicker(
                      selectedId: settings.boardThemeId,
                      onChanged: settings.setBoardThemeId,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Section(
                    title: 'Background',
                    child: _BackdropPicker(
                      selectedId: settings.backdropId,
                      onChanged: settings.setBackdropId,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Section(
                    title: 'Sound & haptics',
                    child: Column(
                      children: [
                        _SwitchRow(
                          icon: Icons.volume_up_rounded,
                          label: 'Sound effects',
                          value: settings.soundEnabled,
                          onChanged: settings.setSoundEnabled,
                        ),
                        if (settings.soundEnabled)
                          _VolumeRow(
                            key: const ValueKey('sound-volume'),
                            label: 'Sound effects volume',
                            value: settings.soundVolume,
                            onChanged: (v) {
                              settings.setSoundVolume(v);
                              // A sample at the new level.
                              AudioService.instance.play(GameEvent.tokenHome);
                            },
                          ),
                        Divider(height: 1, color: context.palette.surfaceLine),
                        _SwitchRow(
                          icon: Icons.music_note_rounded,
                          label: 'Music',
                          value: settings.musicEnabled,
                          onChanged: settings.setMusicEnabled,
                        ),
                        if (settings.musicEnabled)
                          _VolumeRow(
                            key: const ValueKey('music-volume'),
                            label: 'Music volume',
                            value: settings.musicVolume,
                            onChanged: settings.setMusicVolume,
                          ),
                        Divider(height: 1, color: context.palette.surfaceLine),
                        _SwitchRow(
                          icon: Icons.vibration_rounded,
                          label: 'Vibration',
                          value: settings.hapticsEnabled,
                          onChanged: settings.setHapticsEnabled,
                        ),
                      ],
                    ),
                  ),
                  const _PrivacySection(),
                  const SizedBox(height: 24),
                  const _Section(
                    title: 'About',
                    child: _AboutCard(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A labelled section: a heading over a rounded surface card holding [child].
class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            title,
            style: AppTextStyles.title
                .copyWith(fontSize: 15, color: context.palette.inkSoft),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: context.palette.surfaceLine),
            boxShadow: kSoftShadow,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: child,
        ),
      ],
    );
  }
}

/// System / Light / Dark chooser, styled like the setup player-count selector.
class _ThemeModeSelector extends StatelessWidget {
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeModeSelector({required this.mode, required this.onChanged});

  static const _options = [
    (ThemeMode.system, Icons.brightness_auto_rounded, 'System'),
    (ThemeMode.light, Icons.light_mode_rounded, 'Light'),
    (ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final (value, icon, label) in _options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color:
                        value == mode ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.card - 8),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        icon,
                        size: 24,
                        color: value == mode
                            ? Colors.white
                            : context.palette.inkSoft,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: value == mode
                              ? Colors.white
                              : context.palette.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The themes from the [CosmeticCatalog] as a grid of mini boards, each shown
/// as it looks in the current light/dark mode. Tap to equip. Below the grid, a
/// live strip shows the equipped theme's pieces: its token design, its
/// "ready to move" animation and its dice (a theme sets them all; they aren't
/// picked separately).
class _BoardThemePicker extends StatelessWidget {
  final String selectedId;
  final ValueChanged<String> onChanged;

  const _BoardThemePicker({required this.selectedId, required this.onChanged});

  static const double _gap = 10;
  static const int _perRow = 3;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) {
          final tile = (box.maxWidth - _gap * (_perRow - 1)) / _perRow;
          final equipped = CosmeticCatalog.board(selectedId);
          final skin = equipped.skinFor(brightness);
          Widget piece(String key, String label, Widget preview) => Column(
                key: ValueKey(key),
                children: [
                  preview,
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
              );
          final grid = Wrap(
            spacing: _gap,
            runSpacing: 12,
            children: [
              for (final item in CosmeticCatalog.boards)
                _PickerTile(
                  key: ValueKey('board-theme-${item.id}'),
                  name: item.name,
                  semanticLabel: '${item.name} board theme',
                  preview: BoardThemePreview(
                    skin: item.skinFor(brightness),
                    size: tile - 8,
                  ),
                  width: tile,
                  selected: item.id == selectedId,
                  ink: palette.ink,
                  inkSoft: palette.inkSoft,
                  onTap: () => onChanged(item.id),
                ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              grid,
              const SizedBox(height: 14),
              Divider(height: 1, color: palette.surfaceLine),
              const SizedBox(height: 12),
              Text(
                '${equipped.name} pieces',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.inkSoft,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  piece(
                    'theme-pieces-tokens',
                    'Tokens',
                    TokenStylePreview(
                        style: equipped.tokenStyle, size: tile - 8, skin: skin),
                  ),
                  const SizedBox(width: _gap),
                  piece(
                    'theme-pieces-highlight',
                    'Ready to move',
                    HighlightPreview(
                      highlight: equipped.highlight,
                      style: equipped.tokenStyle,
                      size: tile - 8,
                      skin: skin,
                    ),
                  ),
                  const SizedBox(width: _gap),
                  piece(
                    'theme-pieces-dice',
                    'Dice',
                    DiceStylePreview(
                        style: equipped.diceStyle, size: tile - 8, skin: skin),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The game screens' backdrops (F17) from the [CosmeticCatalog], each as a
/// small tile: the pattern as it paints behind the equipped theme's board.
/// Tap to equip. Picked apart from the game theme (user decision).
class _BackdropPicker extends StatelessWidget {
  final String selectedId;
  final ValueChanged<String> onChanged;

  const _BackdropPicker({required this.selectedId, required this.onChanged});

  static const double _gap = 10;
  static const int _perRow = 3;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) {
          final tile = (box.maxWidth - _gap * (_perRow - 1)) / _perRow;
          final preview = Size(tile - 8, (tile - 8) * 0.9);
          return Wrap(
            spacing: _gap,
            runSpacing: 12,
            children: [
              for (final item in CosmeticCatalog.backdrops)
                _PickerTile(
                  key: ValueKey('backdrop-${item.id}'),
                  name: item.name,
                  semanticLabel: '${item.name} background',
                  preview: BackdropPreview(skin: item.skin, size: preview),
                  width: tile,
                  selected: item.id == selectedId,
                  ink: palette.ink,
                  inkSoft: palette.inkSoft,
                  onTap: () => onChanged(item.id),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One choice in a cosmetics picker: a [preview] over its [name], ringed and
/// ticked when [selected].
class _PickerTile extends StatelessWidget {
  final String name;
  final String semanticLabel;
  final Widget preview;
  final double width;
  final bool selected;
  final Color ink;
  final Color inkSoft;
  final VoidCallback onTap;

  const _PickerTile({
    super.key,
    required this.name,
    required this.semanticLabel,
    required this.preview,
    required this.width,
    required this.selected,
    required this.ink,
    required this.inkSoft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(width * 0.17),
                      border: Border.all(
                        color:
                            selected ? AppColors.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: preview,
                  ),
                  if (selected)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        padding: const EdgeInsets.all(2),
                        child: const Icon(Icons.check_rounded,
                            size: 14, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? ink : inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: context.palette.inkSoft, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.palette.ink,
              ),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// A volume slider under its switch row, indented to the label. It follows
/// the finger locally and reports once, on release, so a drag saves one
/// value instead of dozens.
class _VolumeRow extends StatefulWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _VolumeRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_VolumeRow> createState() => _VolumeRowState();
}

class _VolumeRowState extends State<_VolumeRow> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 38, bottom: 4),
      child: Row(
        children: [
          Icon(Icons.volume_down_rounded,
              color: context.palette.inkSoft, size: 18),
          Expanded(
            child: Slider(
              value: _dragging ?? widget.value,
              semanticFormatterCallback: (v) =>
                  '${widget.label} ${(v * 100).round()}%',
              onChanged: (v) => setState(() => _dragging = v),
              onChangeEnd: (v) {
                setState(() => _dragging = null);
                widget.onChanged(v);
              },
            ),
          ),
          Icon(Icons.volume_up_rounded,
              color: context.palette.inkSoft, size: 18),
        ],
      ),
    );
  }
}

/// "Privacy choices": reopens Google's ad-consent form. Shown only where the
/// consent flow says the app must offer it (EEA/UK users); hidden elsewhere,
/// on unsupported platforms, and in tests. Includes its own trailing gap.
class _PrivacySection extends StatelessWidget {
  const _PrivacySection();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdsService.instance.privacyOptionsRequired,
      builder: (context, required, _) {
        if (!required) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: _Section(
            title: 'Privacy',
            child: InkWell(
              key: const ValueKey('privacy-choices'),
              onTap: AdsService.instance.showPrivacyOptions,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Icon(Icons.privacy_tip_outlined,
                        color: context.palette.inkSoft, size: 24),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Privacy choices (ads)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: context.palette.ink,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: context.palette.inkSoft),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDeep],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.casino_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Board Games',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ludo & Snakes and Ladders · v1',
                  style: AppTextStyles.body
                      .copyWith(fontSize: 13, color: context.palette.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
