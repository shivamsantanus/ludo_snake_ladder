import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the phone's screen from switching itself off while an online match
/// is open (R1 two-phone pass, 2026-12-11).
///
/// Why: during a run of turns the host covers for a locked phone, nobody
/// touches the host's phone; its screen timed out, the app went to the
/// background, and with `MatchSync.setForeground` that counts as the host
/// leaving, so the match paused for everyone. Hotseat games don't need it.
///
/// Android only (`MainActivity` sets `FLAG_KEEP_SCREEN_ON`, which needs no
/// permission). Elsewhere, and in tests without a handler, it does nothing.
class ScreenAwake {
  ScreenAwake._();

  @visibleForTesting
  static const MethodChannel channel = MethodChannel('boardgames/screen');

  static Future<void> keepOn(bool on) async {
    try {
      await channel.invokeMethod<void>('keepOn', on);
    } on MissingPluginException {
      // Not Android, or a test: nothing to do.
    } on PlatformException catch (e) {
      debugPrint('ScreenAwake: $e');
    }
  }
}
