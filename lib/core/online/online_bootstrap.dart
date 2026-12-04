import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_online_backend.dart';
import 'memory_online_backend.dart';
import 'online_backend.dart';

/// Resolves which [OnlineBackend] this build should use.
///
/// Firebase is initialized **lazily**, the first time someone opens the lobby,
/// rather than in `main()` — the games must never wait on (or be broken by)
/// the network, and most sessions never touch online play at all.
///
/// If initialization fails for any reason — `flutterfire configure` hasn't
/// been run, no `google-services.json`, an unsupported platform, no
/// connectivity at startup — this falls back to [MemoryOnlineBackend] instead
/// of throwing. The lobby then shows its "Preview only" notice, because
/// [OnlineBackend.isNetworked] is false, so a player is told plainly that
/// their room can't reach anyone rather than being dropped into a broken
/// screen.
///
/// NOTE: this calls `Firebase.initializeApp()` with no explicit options, which
/// reads the native config `flutterfire configure` generates
/// (`google-services.json` on Android — the only shipped target). If web or
/// desktop is ever added, pass `options: DefaultFirebaseOptions.currentPlatform`
/// from the generated `firebase_options.dart`, which those platforms require.
Future<OnlineBackend> resolveOnlineBackend() => _resolved ??= _resolve();

Future<OnlineBackend>? _resolved;

/// Drop the cached backend so the next call re-resolves. Tests only.
@visibleForTesting
void resetOnlineBackendForTest() => _resolved = null;

Future<OnlineBackend> _resolve() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    return FirebaseOnlineBackend();
  } catch (e) {
    debugPrint(
      'Firebase unavailable, using the offline lobby preview instead: $e',
    );
    return MemoryOnlineBackend();
  }
}
