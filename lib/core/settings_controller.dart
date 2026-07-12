import 'package:flutter/material.dart';

/// App-wide user preferences: theme mode plus sound/haptics toggles.
///
/// In-memory for now (resets on relaunch); it's a plain [ChangeNotifier] so a
/// persistence layer (e.g. a `Persistence` chunk using shared_preferences) can
/// be dropped in later by loading values in the constructor and saving in each
/// setter, without touching the widgets that listen to it.
class SettingsController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void setSoundEnabled(bool value) {
    if (value == _soundEnabled) return;
    _soundEnabled = value;
    notifyListeners();
  }

  void setHapticsEnabled(bool value) {
    if (value == _hapticsEnabled) return;
    _hapticsEnabled = value;
    notifyListeners();
  }
}
