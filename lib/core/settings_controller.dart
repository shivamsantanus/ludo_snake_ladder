import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cosmetics/board_look.dart';
import '../cosmetics/cosmetic_catalog.dart';
import '../cosmetics/dice_styles.dart';
import '../cosmetics/token_skin.dart';

/// App-wide user preferences: theme mode, the equipped theme (a
/// [CosmeticCatalog] id, which sets the board, the token design and the
/// "ready to move" animation together), the game screens' backdrop (another
/// catalog id, picked apart from the theme, F17), and the sound, music and
/// haptics toggles. Screens below the app reach it with [SettingsScope.of].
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
  static const musicKey = 'settings.music';
  static const backdropKey = 'settings.backdrop';
  static const soundVolumeKey = 'settings.soundVolume';
  static const musicVolumeKey = 'settings.musicVolume';

  /// Starting volumes (0–1). Music sits under the effects by default.
  static const defaultSoundVolume = 1.0;
  static const defaultMusicVolume = 0.5;

  ThemeMode _themeMode;
  bool _soundEnabled;
  bool _musicEnabled;
  bool _hapticsEnabled;
  double _soundVolume;
  double _musicVolume;
  String _boardThemeId;
  String _backdropId;
  final bool _persist;

  /// In-memory settings with the given starting values. Nothing is saved.
  SettingsController({
    ThemeMode themeMode = ThemeMode.system,
    bool soundEnabled = true,
    bool musicEnabled = true,
    bool hapticsEnabled = true,
    double soundVolume = defaultSoundVolume,
    double musicVolume = defaultMusicVolume,
    String boardThemeId = CosmeticCatalog.defaultBoardId,
    String backdropId = CosmeticCatalog.defaultBackdropId,
  }) : this._(
          themeMode: themeMode,
          sound: soundEnabled,
          music: musicEnabled,
          haptics: hapticsEnabled,
          soundVolume: _clampVolume(soundVolume, defaultSoundVolume),
          musicVolume: _clampVolume(musicVolume, defaultMusicVolume),
          boardThemeId: CosmeticCatalog.board(boardThemeId).id,
          backdropId: CosmeticCatalog.backdrop(backdropId).id,
          persist: false,
        );

  SettingsController._({
    required ThemeMode themeMode,
    required bool sound,
    required bool music,
    required bool haptics,
    required double soundVolume,
    required double musicVolume,
    required String boardThemeId,
    required String backdropId,
    required bool persist,
  })  : _themeMode = themeMode,
        _soundEnabled = sound,
        _musicEnabled = music,
        _hapticsEnabled = haptics,
        _soundVolume = soundVolume,
        _musicVolume = musicVolume,
        _boardThemeId = boardThemeId,
        _backdropId = backdropId,
        _persist = persist;

  /// Loads the saved settings (defaults for anything missing or unreadable)
  /// and returns a controller that saves each change.
  static Future<SettingsController> load() async {
    var themeMode = ThemeMode.system;
    var sound = true;
    var music = true;
    var haptics = true;
    var soundVolume = defaultSoundVolume;
    var musicVolume = defaultMusicVolume;
    var boardTheme = CosmeticCatalog.defaultBoardId;
    var backdrop = CosmeticCatalog.defaultBackdropId;
    try {
      final prefs = await SharedPreferences.getInstance();
      themeMode = _themeModeFromName(prefs.getString(themeModeKey));
      sound = prefs.getBool(soundKey) ?? true;
      music = prefs.getBool(musicKey) ?? true;
      haptics = prefs.getBool(hapticsKey) ?? true;
      soundVolume = _readVolume(prefs, soundVolumeKey, defaultSoundVolume);
      musicVolume = _readVolume(prefs, musicVolumeKey, defaultMusicVolume);
      // An unknown or removed id falls back to the default item.
      boardTheme = CosmeticCatalog.board(prefs.getString(boardThemeKey)).id;
      backdrop = CosmeticCatalog.backdrop(prefs.getString(backdropKey)).id;
    } catch (e) {
      debugPrint('SettingsController.load failed (using defaults): $e');
    }
    return SettingsController._(
      themeMode: themeMode,
      sound: sound,
      music: music,
      haptics: haptics,
      soundVolume: soundVolume,
      musicVolume: musicVolume,
      boardThemeId: boardTheme,
      backdropId: backdrop,
      persist: true,
    );
  }

  static ThemeMode _themeModeFromName(String? name) {
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return ThemeMode.system;
  }

  /// A saved or passed-in volume kept to 0–1; a missing or broken value
  /// (null, NaN) falls back to [fallback].
  static double _clampVolume(double? v, double fallback) =>
      v == null || v.isNaN ? fallback : v.clamp(0.0, 1.0).toDouble();

  /// A saved volume, or [fallback] when it is missing or not a number (a
  /// wrong type must not reset the other settings with it).
  static double _readVolume(
      SharedPreferences prefs, String key, double fallback) {
    final v = prefs.get(key);
    return _clampVolume(v is num ? v.toDouble() : null, fallback);
  }

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;

  /// Background music on/off (the game screens' loop, `MusicService`).
  bool get musicEnabled => _musicEnabled;

  /// Sound-effects volume, 0–1 (applies while [soundEnabled]).
  double get soundVolume => _soundVolume;

  /// Background-music volume, 0–1 (applies while [musicEnabled]).
  double get musicVolume => _musicVolume;

  /// The equipped board theme's catalog id (always a known id).
  String get boardThemeId => _boardThemeId;

  /// The equipped board theme.
  BoardThemeItem get boardTheme => CosmeticCatalog.board(_boardThemeId);

  /// The equipped theme's pieces (token style + highlight).
  TokenSkin get tokenSkin => boardTheme.tokenSkin;

  /// The equipped theme's dice.
  DiceSkin get diceSkin => boardTheme.diceSkin;

  /// The equipped theme's snakes, ladders and move effects.
  BoardLook get boardLook => boardTheme.look;

  /// The equipped backdrop's catalog id (always a known id).
  String get backdropId => _backdropId;

  /// The equipped backdrop behind the game screens.
  BackdropItem get backdrop => CosmeticCatalog.backdrop(_backdropId);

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

  /// Equips the backdrop [id]. Ids not in the catalog are ignored.
  void setBackdropId(String id) {
    if (id == _backdropId || !CosmeticCatalog.hasBackdrop(id)) return;
    _backdropId = id;
    notifyListeners();
    _save((prefs) => prefs.setString(backdropKey, id));
  }

  /// Puts back the free defaults for any equipped item that [owns] says
  /// isn't owned (F11), e.g. after the wallet's data was cleared on its own.
  void keepOwned(bool Function(String id) owns) {
    if (!owns(_boardThemeId)) setBoardThemeId(CosmeticCatalog.defaultBoardId);
    if (!owns(_backdropId)) setBackdropId(CosmeticCatalog.defaultBackdropId);
  }

  void setSoundEnabled(bool value) {
    if (value == _soundEnabled) return;
    _soundEnabled = value;
    notifyListeners();
    _save((prefs) => prefs.setBool(soundKey, value));
  }

  void setMusicEnabled(bool value) {
    if (value == _musicEnabled) return;
    _musicEnabled = value;
    notifyListeners();
    _save((prefs) => prefs.setBool(musicKey, value));
  }

  /// Sets the effects volume (kept to 0–1). Saved on every call, so a
  /// slider should call it on release, not on every drag tick.
  void setSoundVolume(double value) {
    final v = _clampVolume(value, _soundVolume);
    if (v == _soundVolume) return;
    _soundVolume = v;
    notifyListeners();
    _save((prefs) => prefs.setDouble(soundVolumeKey, v));
  }

  /// Sets the music volume (kept to 0–1). Saved on every call.
  void setMusicVolume(double value) {
    final v = _clampVolume(value, _musicVolume);
    if (v == _musicVolume) return;
    _musicVolume = v;
    notifyListeners();
    _save((prefs) => prefs.setDouble(musicVolumeKey, v));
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

/// Puts the app's [SettingsController] within reach of every screen, so the
/// game screens' settings gear (F17) can flip sound, music and vibration
/// without the controller being passed down every route. Widgets that read
/// it rebuild when a setting changes.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController settings,
    required super.child,
  }) : super(notifier: settings);

  /// The nearest scope's controller, or null outside one (a bare test app).
  static SettingsController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;
}
