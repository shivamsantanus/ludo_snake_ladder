import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import 'game_event.dart';
import 'settings_controller.dart';

/// How strongly the engine fallback ([HapticFeedback]) answers an event when
/// there's no dedicated vibrator.
enum HapticWeight { tick, light, medium, buzz, celebrate }

/// One event's buzz: a vibrator pattern (`[wait, on, wait, on, …]` in ms), an
/// optional strength (1–255, used where the motor supports it), and the
/// fallback weight.
@immutable
class HapticPattern {
  final List<int> pattern;
  final int? amplitude;
  final HapticWeight weight;

  const HapticPattern(this.pattern, this.weight, {this.amplitude});
}

/// Fires a device vibration for each [GameEvent], honouring the user's
/// "Vibration" toggle in [SettingsController].
///
/// Drives the phone's vibrator directly via the `vibration` plugin, which works
/// even when the OS "touch/haptic feedback" system setting is off (notably on
/// MIUI/Xiaomi, where the engine's [HapticFeedback] is silently suppressed).
/// Falls back to [HapticFeedback] when no dedicated vibrator is available (e.g.
/// most emulators, web, desktop) so it degrades gracefully instead of erroring.
///
/// Rides the same [GameEvent] stream as the audio layer — the game emits, the
/// screen forwards. The screens send the routine beats (roll, hops, …) only
/// for a turn played on this device, so a bot's or a remote player's walk
/// doesn't buzz the phone; turning points always buzz.
class HapticsService {
  HapticsService._();
  static final HapticsService instance = HapticsService._();

  /// Event -> buzz. Routine beats are short and soft (a hop is a tick you
  /// barely feel); the turning points keep the buzzes from before F3.
  static const Map<GameEvent, HapticPattern> patterns = {
    GameEvent.diceRoll:
        HapticPattern([0, 18], HapticWeight.light, amplitude: 70),
    GameEvent.step: HapticPattern([0, 10], HapticWeight.tick, amplitude: 45),
    GameEvent.tokenOut:
        HapticPattern([0, 35], HapticWeight.light, amplitude: 120),
    GameEvent.tokenHome:
        HapticPattern([0, 40, 60, 60], HapticWeight.medium, amplitude: 180),
    GameEvent.bonusRoll:
        HapticPattern([0, 25, 45, 25], HapticWeight.light, amplitude: 140),
    GameEvent.capture: HapticPattern([0, 90], HapticWeight.buzz),
    GameEvent.snakeBite: HapticPattern([0, 120], HapticWeight.buzz),
    GameEvent.ladderClimb: HapticPattern([0, 60], HapticWeight.buzz),
    // Celebratory triple pulse.
    GameEvent.win:
        HapticPattern([0, 130, 90, 130, 90, 220], HapticWeight.celebrate),
    GameEvent.placed:
        HapticPattern([0, 130, 90, 130, 90, 220], HapticWeight.celebrate),
  };

  SettingsController? _settings;
  bool _hasVibrator = false;
  bool _hasAmplitude = false;

  Future<void> configure(SettingsController settings) async {
    _settings = settings;
    try {
      _hasVibrator = (await Vibration.hasVibrator()) == true;
      _hasAmplitude =
          _hasVibrator && (await Vibration.hasAmplitudeControl()) == true;
    } catch (_) {
      _hasVibrator = false;
      _hasAmplitude = false;
    }
  }

  Future<void> feedback(GameEvent event) async {
    if (_settings?.hapticsEnabled != true) return;
    final p = patterns[event];
    if (p == null) return;
    if (kDebugMode) {
      debugPrint('HapticsService: $event (vibrator=$_hasVibrator)');
    }

    if (_hasVibrator) {
      try {
        final amp = _hasAmplitude ? p.amplitude : null;
        if (p.pattern.length == 2) {
          await Vibration.vibrate(
              duration: p.pattern[1], amplitude: amp ?? -1);
        } else if (amp != null) {
          await Vibration.vibrate(pattern: p.pattern, intensities: [
            for (var i = 0; i < p.pattern.length; i++) i.isOdd ? amp : 0
          ]);
        } else {
          await Vibration.vibrate(pattern: p.pattern);
        }
        return;
      } catch (_) {
        // Fall through to the engine fallback below.
      }
    }

    // No dedicated vibrator (or the plugin failed) — use the Flutter engine.
    switch (p.weight) {
      case HapticWeight.tick:
        await HapticFeedback.selectionClick();
      case HapticWeight.light:
        await HapticFeedback.lightImpact();
      case HapticWeight.medium:
        await HapticFeedback.mediumImpact();
      case HapticWeight.buzz:
        await HapticFeedback.vibrate();
      case HapticWeight.celebrate:
        await HapticFeedback.vibrate();
        await Future<void>.delayed(const Duration(milliseconds: 160));
        await HapticFeedback.vibrate();
    }
  }
}
