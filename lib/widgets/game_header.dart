import 'package:flutter/material.dart';

import '../core/emotes.dart';
import '../core/settings_controller.dart';
import '../theme/app_theme.dart';
import 'emotes.dart';

/// The game screens' slim title row (F17), in place of a Material app bar so
/// the backdrop runs behind it: back · title · pause (local matches only) ·
/// emote (online, F5) · How to play · settings gear.
///
/// Back goes through the route's `PopScope` (so "Leave the game?" still
/// guards a match in progress). The gear opens [GameSettingsPopover]; it is
/// left out where no [SettingsScope] is above (a bare test app).
class GameHeader extends StatelessWidget {
  static const double height = 44;

  /// With a [middle] (landscape's ad, F6): the banner's 50 plus its padding.
  static const double stripHeight = 58;

  final String title;

  /// Opens the game's How to play page.
  final VoidCallback onHelp;

  /// Pauses the match (F20). Null leaves the button out: online, where the
  /// other seats keep playing, and once the match is over.
  final VoidCallback? onPause;

  /// Sends a quick emote (F5, online only), picked from the tray the button
  /// opens. Null leaves the button out: local play, and once the match is
  /// over or this player is out of it.
  final ValueChanged<Emote>? onEmote;

  /// False greys the emote button out for a moment after sending one.
  final bool emoteReady;

  /// Landscape (F6): what sits between the title and the icons, the ad. The
  /// title then moves left, beside the back button.
  final Widget? middle;

  const GameHeader({
    super.key,
    required this.title,
    required this.onHelp,
    this.onPause,
    this.onEmote,
    this.emoteReady = true,
    this.middle,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = SettingsScope.of(context);
    final titleText = Text(
      title,
      textAlign: middle == null ? TextAlign.center : TextAlign.start,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: AppTextStyles.fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: palette.ink,
        letterSpacing: 0.3,
      ),
    );
    return SizedBox(
      height: middle == null ? height : stripHeight,
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('game-header-back'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.maybePop(context),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.arrow_back_rounded, color: palette.ink, size: 22),
          ),
          if (middle case final middle?) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: titleText,
            ),
            Expanded(child: Center(child: middle)),
          ] else
            Expanded(child: titleText),
          if (onEmote case final onEmote?)
            _EmoteButton(onEmote: onEmote, ready: emoteReady),
          if (onPause != null)
            IconButton(
              key: const ValueKey('game-header-pause'),
              tooltip: 'Pause',
              onPressed: onPause,
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.pause_rounded, color: palette.inkSoft, size: 23),
            ),
          IconButton(
            key: const ValueKey('game-header-help'),
            tooltip: 'How to play',
            onPressed: onHelp,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.help_outline_rounded,
                color: palette.inkSoft, size: 21),
          ),
          if (settings != null) _SettingsGear(settings: settings),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}

class _EmoteButton extends StatelessWidget {
  final ValueChanged<Emote> onEmote;
  final bool ready;

  const _EmoteButton({required this.onEmote, required this.ready});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('game-header-emote'),
      tooltip: 'Send an emote',
      onPressed: ready ? () => showEmoteTray(context, onEmote) : null,
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.add_reaction_outlined,
          color: context.palette.inkSoft.withValues(alpha: ready ? 1 : 0.35),
          size: 22),
    );
  }
}

class _SettingsGear extends StatelessWidget {
  final SettingsController settings;

  const _SettingsGear({required this.settings});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('game-header-settings'),
      tooltip: 'Settings',
      onPressed: () => showGameSettings(context, settings),
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.settings_rounded,
          color: context.palette.inkSoft, size: 21),
    );
  }
}

/// Opens [GameSettingsPopover] hanging just under [anchor] (the gear), its
/// right edge a little in from the gear's, over a faint scrim. A tap outside
/// closes it. It keeps the look of the screen it opens from (a game theme's
/// chrome, a dark backdrop's panels).
Future<void> showGameSettings(
    BuildContext anchor, SettingsController settings) {
  final navigator = Navigator.of(anchor);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final button = anchor.findRenderObject()! as RenderBox;
  final corner = button.localToGlobal(
    button.size.bottomRight(Offset.zero),
    ancestor: overlay,
  );
  final themes = InheritedTheme.capture(from: anchor, to: navigator.context);
  return showGeneralDialog<void>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.12),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, _, __) => themes.wrap(
      Stack(
        children: [
          Positioned(
            top: corner.dy + 2,
            right: overlay.size.width - corner.dx + 10,
            child: GameSettingsPopover(settings: settings),
          ),
        ],
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curved),
          alignment: Alignment.topRight,
          child: child,
        ),
      );
    },
  );
}

/// The settings gear's card (F17 pick "B"): three round icon toggles in a
/// row, Sound · Music · Vibration. Tap one to mute it: its icon turns to the
/// crossed-out one and its label greys. Changes apply (and save) at once.
class GameSettingsPopover extends StatelessWidget {
  final SettingsController settings;

  const GameSettingsPopover({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Container(
        key: const ValueKey('game-settings-popover'),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.surfaceLine),
          boxShadow: const [
            BoxShadow(
              color: Color(0x263A342B),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          // Gives the labels the theme's text style; the toggles draw no ink.
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Toggle(
                  key: const ValueKey('game-settings-sound'),
                  on: Icons.volume_up_outlined,
                  off: Icons.volume_off_outlined,
                  label: 'Sound',
                  value: settings.soundEnabled,
                  onChanged: settings.setSoundEnabled,
                ),
                const SizedBox(width: 14),
                _Toggle(
                  key: const ValueKey('game-settings-music'),
                  on: Icons.music_note_outlined,
                  off: Icons.music_off_outlined,
                  label: 'Music',
                  value: settings.musicEnabled,
                  onChanged: settings.setMusicEnabled,
                ),
                const SizedBox(width: 14),
                _Toggle(
                  key: const ValueKey('game-settings-vibration'),
                  on: Icons.vibration_outlined,
                  off: Icons.mobile_off_outlined,
                  label: 'Vibration',
                  value: settings.hapticsEnabled,
                  onChanged: settings.setHapticsEnabled,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One round toggle. No Material ink: a splash sized for the whole button
/// (circle + label) spilled over the label and its neighbours (seen on the
/// phone). Instead the circle dips while pressed and springs back, its
/// colour fades, and the icon swaps with a quick scale.
class _Toggle extends StatefulWidget {
  final IconData on;
  final IconData off;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Toggle({
    super.key,
    required this.on,
    required this.off,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_Toggle> createState() => _ToggleState();
}

class _ToggleState extends State<_Toggle> {
  bool _pressed = false;

  void _press(bool down) {
    if (down != _pressed) setState(() => _pressed = down);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = Theme.of(context).colorScheme.primary;
    final value = widget.value;
    return Semantics(
      button: true,
      toggled: value,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: () => widget.onChanged(!value),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: _pressed ? 0.88 : 1,
              duration: Duration(milliseconds: _pressed ? 90 : 220),
              curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value
                      ? accent.withValues(alpha: 0.12)
                      : palette.ink.withValues(alpha: 0.05),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.6, end: 1.0).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    value ? widget.on : widget.off,
                    key: ValueKey(value),
                    size: 21,
                    color: value ? accent : palette.inkSoft,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: value ? palette.ink : palette.inkSoft,
              ),
              child: Text(widget.label),
            ),
          ],
        ),
      ),
    );
  }
}
