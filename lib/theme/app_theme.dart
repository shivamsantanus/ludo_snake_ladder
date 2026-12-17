import 'package:flutter/material.dart';

import '../cosmetics/backdrops.dart';
import '../cosmetics/board_look.dart';
import '../cosmetics/dice_styles.dart';
import '../cosmetics/token_skin.dart';
import 'board_skin.dart';

/// Centralized design system for the app — "playful board-game" style.
///
/// Everything visual (colours, text styles, button/card shapes) lives here so
/// every page stays consistent and a dark theme can be added later without
/// touching each screen. Pages read from `Theme.of(context)` and the semantic
/// helpers on [AppColors] / [AppTextStyles] / [AppRadii].
class AppColors {
  AppColors._();

  /// Brand accent — warm wood/amber, the "board" colour. Constant across light
  /// and dark. (Theme-dependent surface/ink tones live on [AppPalette].)
  static const Color primary = Color(0xFFB5763A);
  static const Color primaryDeep = Color(0xFF8A5626);

  /// The four classic player colours (shared with game logic's palette).
  static const Color playerRed = Color(0xFFD64545);
  static const Color playerGreen = Color(0xFF3FA34D);
  static const Color playerAmber = Color(0xFFE6A817);
  static const Color playerBlue = Color(0xFF3E7CB1);

  static const List<Color> players = [
    playerRed,
    playerGreen,
    playerAmber,
    playerBlue,
  ];
}

/// Corner radii — generous and rounded for the tactile, friendly feel.
class AppRadii {
  AppRadii._();
  static const double card = 22;
  static const double button = 18;
  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(card));
  static const BorderRadius buttonRadius =
      BorderRadius.all(Radius.circular(button));
}

/// Theme-dependent surface/ink colours, resolved per brightness. Screens read
/// these via `context.palette` so light and dark stay a single switch. The
/// brand accent and player colours live on [AppColors] (constant across
/// themes). [AppColors]' own paper/ink/surface constants remain the light
/// values so any const context still compiles.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color paper;
  final Color paperDeep;
  final Color ink;
  final Color inkSoft;
  final Color surface;
  final Color surfaceLine;

  const AppPalette({
    required this.paper,
    required this.paperDeep,
    required this.ink,
    required this.inkSoft,
    required this.surface,
    required this.surfaceLine,
  });

  static const AppPalette light = AppPalette(
    paper: Color(0xFFF6F3EA),
    paperDeep: Color(0xFFEDE7D6),
    ink: Color(0xFF3A342B),
    inkSoft: Color(0xFF6B6355),
    surface: Color(0xFFFFFDF7),
    surfaceLine: Color(0xFFDED6C2),
  );

  static const AppPalette dark = AppPalette(
    paper: Color(0xFF1E1B16),
    paperDeep: Color(0xFF15120E),
    ink: Color(0xFFF2ECDD),
    inkSoft: Color(0xFFB0A794),
    surface: Color(0xFF2A251E),
    surfaceLine: Color(0xFF3D362C),
  );

  /// The Neon theme's game-screen chrome: indigo-violet panels on its navy
  /// table (dark). Carried by `BoardSkin.neon.palette`.
  static const AppPalette neon = AppPalette(
    paper: Color(0xFF16142E),
    paperDeep: Color(0xFF0B0A1C),
    ink: Color(0xFFEDE8FF),
    inkSoft: Color(0xFFA79BD0),
    surface: Color(0xFF1F1A3E),
    surfaceLine: Color(0xFF473A7E),
  );

  @override
  AppPalette copyWith({
    Color? paper,
    Color? paperDeep,
    Color? ink,
    Color? inkSoft,
    Color? surface,
    Color? surfaceLine,
  }) {
    return AppPalette(
      paper: paper ?? this.paper,
      paperDeep: paperDeep ?? this.paperDeep,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      surface: surface ?? this.surface,
      surfaceLine: surfaceLine ?? this.surfaceLine,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      paper: Color.lerp(paper, other.paper, t)!,
      paperDeep: Color.lerp(paperDeep, other.paperDeep, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLine: Color.lerp(surfaceLine, other.surfaceLine, t)!,
    );
  }
}

/// `context.palette` → the active [AppPalette] for light/dark.
extension AppPaletteX on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

/// Named text styles layered on the theme's text theme. Colours are left unset
/// so text inherits the theme's ink (light) or near-white (dark) automatically.
class AppTextStyles {
  AppTextStyles._();

  /// The app font. Android's system default, named explicitly so styles that
  /// don't inherit from the theme (AppBar title, button text, board
  /// TextPainters) resolve the same everywhere, including in screenshot
  /// renders (tool/screenshots). One place to swap it for a per-theme font.
  static const String fontFamily = 'Roboto';

  static const TextStyle display = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.5,
    height: 1.05,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    height: 1.35,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
  );
}

/// Soft, warm shadow used on cards and raised buttons.
const List<BoxShadow> kSoftShadow = [
  BoxShadow(
    color: Color(0x1A3A342B),
    blurRadius: 18,
    offset: Offset(0, 8),
  ),
];

/// Gives a game screen its board skin's light/dark look ([BoardSkin.chrome]),
/// whatever the app's own mode: Neon's screen is always dark, Wood's always
/// light. A skin with its own [BoardSkin.palette] (Neon) also recolours the
/// screen's chrome with it. A skin that follows the app and has no palette
/// (Classic) passes [child] through as is.
class SkinChrome extends StatelessWidget {
  final Widget child;

  const SkinChrome({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final skin = theme.extension<BoardSkin>() ?? BoardSkin.classic;
    final chrome = skin.chrome ?? theme.brightness;
    final palette = skin.palette;
    if (chrome == theme.brightness &&
        (palette == null || theme.extension<AppPalette>() == palette)) {
      return child;
    }
    return Theme(
      data: AppTheme.build(chrome,
          skin: skin,
          palette: palette,
          tokens: theme.extension<TokenSkin>() ?? TokenSkin.standard,
          dice: theme.extension<DiceSkin>() ?? DiceSkin.standard,
          look: theme.extension<BoardLook>() ?? BoardLook.classic,
          backdrop: theme.extension<BackdropSkin>() ?? BackdropSkin.standard),
      child: child,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => build(Brightness.light);

  static ThemeData get dark => build(Brightness.dark);

  /// The app theme for [brightness], carrying [skin] for the game boards
  /// (read with `context.boardSkin`), [tokens] for their pieces (read with
  /// `context.tokenSkin`) and [dice] for the die (read with
  /// `context.diceSkin`), [look] for the Snakes & Ladders pieces and the move
  /// effects (read with `context.boardLook`) and [backdrop] behind the game screens (read with
  /// `context.backdrop`). [palette] replaces the stock palette for
  /// [brightness] (a skin's own chrome, see [SkinChrome]).
  static ThemeData build(Brightness brightness,
      {BoardSkin skin = BoardSkin.classic,
      TokenSkin tokens = TokenSkin.standard,
      DiceSkin dice = DiceSkin.standard,
      BoardLook look = BoardLook.classic,
      BackdropSkin backdrop = BackdropSkin.standard,
      AppPalette? palette}) {
    palette ??=
        brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    ).copyWith(
      surface: palette.paper,
      primary: AppColors.primary,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.paper,
      textTheme: _textTheme(palette),
      extensions: [palette, skin, tokens, dice, look, backdrop],
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: palette.ink,
        titleTextStyle: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: palette.ink,
          letterSpacing: 0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          textStyle: AppTextStyles.button,
          elevation: 2,
          shadowColor: const Color(0x33000000),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape:
              const RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
        ),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: AppColors.primary,
        thumbColor: AppColors.primary,
        overlayColor: AppColors.primary.withValues(alpha: 0.15),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : null),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.primary.withValues(alpha: 0.4)
                : null),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: palette.surfaceLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: palette.surfaceLine),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        labelStyle: TextStyle(color: palette.inkSoft),
        floatingLabelStyle: const TextStyle(color: AppColors.primary),
      ),
    );
  }

  static TextTheme _textTheme(AppPalette palette) {
    return TextTheme(
      headlineLarge: AppTextStyles.display.copyWith(color: palette.ink),
      titleLarge: AppTextStyles.title.copyWith(color: palette.ink),
      titleMedium:
          AppTextStyles.title.copyWith(fontSize: 17, color: palette.ink),
      bodyMedium: AppTextStyles.body.copyWith(color: palette.inkSoft),
    );
  }
}
