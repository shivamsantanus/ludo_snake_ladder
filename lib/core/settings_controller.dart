import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide user preferences: theme mode plus sound/haptics toggles.
///
/// Two ways to build one:
///  - [SettingsController.load] reads the saved values from
///    `shared_preferences` and saves every later change. The app uses this.
///  - `SettingsController()` holds defaults in memory only, for tests and
///    previews.
///
/// Persistence never crashes the app: a read failure falls back to defaults and
/// a write failure is logged and ignored, the same stance as `GameStorage`.
class SettingsController extends ChangeNotifier {
  // Keys are versioned by prefix so a future format change can migrate.
  static const themeModeKey = 'settings.themeMode';
  static const soundKey = 'settings.sound';
  static const hapticsKey = 'settings.haptics';

  ThemeMode _themeMode;
  bool _soundEnabled;
  bool _hapticsEnabled;
  final bool _persist;

  /// In-memory settings with the given starting values. Nothing is saved.
  SettingsController({
    ThemeMode themeMode = ThemeMode.system,
    bool soundEnabled = true,
    bool hapticsEnabled = true,
  }) : this._(themeMode, soundEnabled, hapticsEnabled, persist: false);

  SettingsController._(
    this._themeMode,
    this._soundEnabled,
    this._hapticsEnabled, {
    required bool persist,
  }) : _persist = persist;

  /// Loads the saved settings (defaults for anything missing or unreadable)
  /// and returns a controller that saves each change.
  static Future<SettingsController> load() async {
    var themeMode = ThemeMode.system;
    var sound = true;
    var haptics = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      themeMode = _themeModeFromName(prefs.getString(themeModeKey));
      sound = prefs.getBool(soundKey) ?? true;
      haptics = prefs.getBool(hapticsKey) ?? true;
    } catch (e) {
      debugPrint('SettingsController.load failed (using defaults): $e');
    }
    return SettingsController._(themeMode, sound, haptics, persist: true);
  }

  static ThemeMode _themeModeFromName(String? name) {
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return ThemeMode.system;
  }

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    _save((prefs) => prefs.setString(themeModeKey, mode.name));
  }

  void setSoundEnabled(bool value) {
    if (value == _soundEnabled) return;
    _soundEnabled = value;
    notifyListeners();
    _save((prefs) => prefs.setBool(soundKey, value));
  }

  void setHapticsEnabled(bool value) {
    if (value == _hapticsEnabled) return;
    _hapticsEnabled = value;
    notifyListeners();
    _save((prefs) => prefs.setBool(hapticsKey, value));
  }

  /// The last pending write, so tests can await it. The UI never waits:
  /// the in-memory value (already applied above) is what matters.
  Future<void> _pendingSave = Future.value();

  @visibleForTesting
  Future<void> get pendingSave => _pendingSave;

  void _save(Future<bool> Function(SharedPreferences prefs) write) {
    if (!_persist) return;
    _pendingSave = _pendingSave.then((_) async {
      try {
        await write(await SharedPreferences.getInstance());
      } catch (e) {
        debugPrint('SettingsController save failed (ignored): $e');
      }
    });
  }
}
