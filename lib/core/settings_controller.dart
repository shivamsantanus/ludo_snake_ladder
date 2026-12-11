import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cosmetics/cosmetic_catalog.dart';
import '../cosmetics/dice_styles.dart';
import '../cosmetics/token_skin.dart';

/// App-wide user preferences: theme mode, the equipped theme (a
/// [CosmeticCatalog] id, which sets the board, the token design and the
/// "ready to move" animation together), and the sound/haptics toggles.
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
  static const boardThemeKey = 'settings.boardTheme';

  ThemeMode _themeMode;
  bool _soundEnabled;
  bool _hapticsEnabled;
  String _boardThemeId;
  final bool _persist;

  /// In-memory settings with the given starting values. Nothing is saved.
  SettingsController({
    ThemeMode themeMode = ThemeMode.system,
    bool soundEnabled = true,
    bool hapticsEnabled = true,
    String boardThemeId = CosmeticCatalog.defaultBoardId,
  }) : this._(themeMode, soundEnabled, hapticsEnabled,
            CosmeticCatalog.board(boardThemeId).id,
            persist: false);

  SettingsController._(
    this._themeMode,
    this._soundEnabled,
    this._hapticsEnabled,
    this._boardThemeId, {
    required bool persist,
  }) : _persist = persist;

  /// Loads the saved settings (defaults for anything missing or unreadable)
  /// and returns a controller that saves each change.
  static Future<SettingsController> load() async {
    var themeMode = ThemeMode.system;
    var sound = true;
    var haptics = true;
    var boardTheme = CosmeticCatalog.defaultBoardId;
    try {
      final prefs = await SharedPreferences.getInstance();
      themeMode = _themeModeFromName(prefs.getString(themeModeKey));
      sound = prefs.getBool(soundKey) ?? true;
      haptics = prefs.getBool(hapticsKey) ?? true;
      // An unknown or removed id falls back to the default theme.
      boardTheme = CosmeticCatalog.board(prefs.getString(boardThemeKey)).id;
    } catch (e) {
      debugPrint('SettingsController.load failed (using defaults): $e');
    }
    return SettingsController._(themeMode, sound, haptics, boardTheme,
        persist: true);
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

  /// The equipped board theme's catalog id (always a known id).
  String get boardThemeId => _boardThemeId;

  /// The equipped board theme.
  BoardThemeItem get boardTheme => CosmeticCatalog.board(_boardThemeId);

  /// The equipped theme's pieces (token style + highlight).
  TokenSkin get tokenSkin => boardTheme.tokenSkin;

  /// The equipped theme's dice.
  DiceSkin get diceSkin => boardTheme.diceSkin;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    _save((prefs) => prefs.setString(themeModeKey, mode.name));
  }

  /// Equips the board theme [id]. Ids not in the catalog are ignored.
  void setBoardThemeId(String id) {
    if (id == _boardThemeId || !CosmeticCatalog.hasBoard(id)) return;
    _boardThemeId = id;
    notifyListeners();
    _save((prefs) => prefs.setString(boardThemeKey, id));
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
