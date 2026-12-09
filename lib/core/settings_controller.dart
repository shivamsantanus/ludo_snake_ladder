import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cosmetics/cosmetic_catalog.dart';
import '../cosmetics/token_skin.dart';

/// App-wide user preferences: theme mode, the equipped cosmetics (board theme,
/// token style and "ready to move" highlight, each a [CosmeticCatalog] id),
/// and the sound/haptics toggles.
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
  static const tokenStyleKey = 'settings.tokenStyle';

  /// Absent = "Match theme": the board theme's own highlight.
  static const highlightKey = 'settings.highlight';

  ThemeMode _themeMode;
  bool _soundEnabled;
  bool _hapticsEnabled;
  String _boardThemeId;
  String _tokenStyleId;
  String? _highlightId;
  final bool _persist;

  /// In-memory settings with the given starting values. Nothing is saved.
  SettingsController({
    ThemeMode themeMode = ThemeMode.system,
    bool soundEnabled = true,
    bool hapticsEnabled = true,
    String boardThemeId = CosmeticCatalog.defaultBoardId,
    String tokenStyleId = CosmeticCatalog.defaultTokenId,
    String? highlightId,
  }) : this._(
            themeMode,
            soundEnabled,
            hapticsEnabled,
            CosmeticCatalog.board(boardThemeId).id,
            CosmeticCatalog.token(tokenStyleId).id,
            CosmeticCatalog.hasHighlight(highlightId) ? highlightId : null,
            persist: false);

  SettingsController._(
    this._themeMode,
    this._soundEnabled,
    this._hapticsEnabled,
    this._boardThemeId,
    this._tokenStyleId,
    this._highlightId, {
    required bool persist,
  }) : _persist = persist;

  /// Loads the saved settings (defaults for anything missing or unreadable)
  /// and returns a controller that saves each change.
  static Future<SettingsController> load() async {
    var themeMode = ThemeMode.system;
    var sound = true;
    var haptics = true;
    var boardTheme = CosmeticCatalog.defaultBoardId;
    var tokenStyle = CosmeticCatalog.defaultTokenId;
    String? highlight;
    try {
      final prefs = await SharedPreferences.getInstance();
      themeMode = _themeModeFromName(prefs.getString(themeModeKey));
      sound = prefs.getBool(soundKey) ?? true;
      haptics = prefs.getBool(hapticsKey) ?? true;
      // An unknown or removed id falls back to the default theme.
      boardTheme = CosmeticCatalog.board(prefs.getString(boardThemeKey)).id;
      tokenStyle = CosmeticCatalog.token(prefs.getString(tokenStyleKey)).id;
      // A removed highlight goes back to matching the theme.
      final savedHighlight = prefs.getString(highlightKey);
      if (CosmeticCatalog.hasHighlight(savedHighlight)) {
        highlight = savedHighlight;
      }
    } catch (e) {
      debugPrint('SettingsController.load failed (using defaults): $e');
    }
    return SettingsController._(
        themeMode, sound, haptics, boardTheme, tokenStyle, highlight,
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

  /// The equipped token style's catalog id (always a known id).
  String get tokenStyleId => _tokenStyleId;

  /// The equipped token style.
  TokenStyleItem get tokenStyle => CosmeticCatalog.token(_tokenStyleId);

  /// The highlight the player picked, or null for "Match theme".
  String? get highlightId => _highlightId;

  /// The highlight in use: the picked one, else the board theme's own.
  HighlightItem get highlight =>
      CosmeticCatalog.highlight(_highlightId ?? boardTheme.highlightId);

  /// The token look for the game boards (style + highlight).
  TokenSkin get tokenSkin =>
      TokenSkin(style: tokenStyle.style, highlight: highlight.highlight);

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

  /// Equips the token style [id]. Ids not in the catalog are ignored.
  void setTokenStyleId(String id) {
    if (id == _tokenStyleId || !CosmeticCatalog.hasToken(id)) return;
    _tokenStyleId = id;
    notifyListeners();
    _save((prefs) => prefs.setString(tokenStyleKey, id));
  }

  /// Picks the highlight [id], or null to match the board theme. Ids not in
  /// the catalog are ignored.
  void setHighlightId(String? id) {
    if (id == _highlightId) return;
    if (id != null && !CosmeticCatalog.hasHighlight(id)) return;
    _highlightId = id;
    notifyListeners();
    _save((prefs) => id == null
        ? prefs.remove(highlightKey)
        : prefs.setString(highlightKey, id));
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
