import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import 'game_event.dart';
import 'settings_controller.dart';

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
/// screen forwards.
class HapticsService {
  HapticsService._();
  static final HapticsService instance = HapticsService._();

  SettingsController? _settings;
  bool _hasVibrator = false;

  Future<void> configure(SettingsController settings) async {
    _settings = settings;
    try {
      _hasVibrator = (await Vibration.hasVibrator()) == true;
    } catch (_) {
      _hasVibrator = false;
    }
  }

  Future<void> feedback(GameEvent event) async {
    if (_settings?.hapticsEnabled != true) return;
    if (kDebugMode) {
      debugPrint('HapticsService: $event (vibrator=$_hasVibrator)');
    }

    if (_hasVibrator) {
      try {
        switch (event) {
          case GameEvent.capture:
            await Vibration.vibrate(duration: 90);
          case GameEvent.snakeBite:
            await Vibration.vibrate(duration: 120);
          case GameEvent.ladderClimb:
            await Vibration.vibrate(duration: 60);
          case GameEvent.win:
          case GameEvent.placed:
            // Celebratory triple pulse.
            await Vibration.vibrate(pattern: [0, 130, 90, 130, 90, 220]);
        }
        return;
      } catch (_) {
        // Fall through to the engine fallback below.
      }
    }

    // No dedicated vibrator (or the plugin failed) — use the Flutter engine.
    if (event == GameEvent.win || event == GameEvent.placed) {
      await HapticFeedback.vibrate();
      await Future<void>.delayed(const Duration(milliseconds: 160));
      await HapticFeedback.vibrate();
    } else {
      await HapticFeedback.vibrate();
    }
  }
}
