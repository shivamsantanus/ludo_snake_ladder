import 'package:flutter/material.dart';

import 'app_theme.dart' show AppPalette;
import 'board_surface.dart';

/// Every colour the two game boards paint with, in one place.
///
/// A [BoardSkin] rides on the app's [ThemeData] as a [ThemeExtension], so the
/// board painters read it with `context.boardSkin` and a theme switch repaints
/// them. Which skin is active comes from the chosen board theme in the
/// cosmetic catalog (`lib/cosmetics/cosmetic_catalog.dart`), resolved for the
/// current light/dark mode.
///
/// Player colours themselves (tokens, the colour on the player cards) are NOT
/// part of a skin: a red player stays the same red everywhere. A skin may only
/// [tonePlayer] them on the board's own fills (yards, lanes, start squares,
/// centre), e.g. to sit them down on a dark board.
@immutable
class BoardSkin extends ThemeExtension<BoardSkin> {
  // ---- Game-screen tabletop (behind the board) ----------------------------
  /// The light/dark look the game screens take with this skin, whatever the
  /// app's own mode (Neon is always dark, Wood always light). Null = follow
  /// the app.
  final Brightness? chrome;

  /// Top / bottom of the game screens' background gradient. Null = the app
  /// palette's paper, as on every other page.
  final Color? tableTop;
  final Color? tableBottom;

  /// The game screens' chrome (app bar, ad slot, player cards, dice tray,
  /// dialogs) in place of the app's stock light/dark palette, so the panels
  /// match the table. Null = the stock palette for [chrome]'s mode.
  final AppPalette? palette;

  // ---- What the boards are made of (F22) ----------------------------------
  /// The picture under both boards' squares, and the frame round them. The
  /// track, safe squares, yard boxes and S&L squares below are see-through to
  /// let it show.
  final BoardSurface surface;

  /// How solid the player colours are on the Ludo board's fills. Keep it
  /// high: what shows through shifts the colour.
  final double playerFillOpacity;

  // ---- Ludo ---------------------------------------------------------------
  final Color ludoTrack;
  final Color ludoLine;
  final Color ludoSafeFill;
  final Color ludoSafeStar;

  /// The rounded box inside each yard that holds the four token slots.
  final Color ludoYardBox;

  /// The arrow on each start square.
  final Color ludoArrow;

  /// The centre medallion, its rim, and its star.
  final Color ludoMedallion;
  final Color ludoMedallionRing;
  final Color ludoMedallionStar;

  /// The board's drop shadow and hairline edge.
  final Color ludoShadow;
  final Color ludoEdge;

  /// Player colours on the board's fills are lerped toward [playerToneTarget]
  /// by [playerToneAmount] (0 = untouched).
  final Color playerToneTarget;
  final double playerToneAmount;

  // ---- Snakes & Ladders ---------------------------------------------------
  final Color snlCellLight;
  final Color snlCellDark;
  final Color snlCellLine;
  final Color snlStartFill;
  final Color snlFinishFill;
  final Color snlStartText;
  final Color snlFinishText;
  final Color snlNumber;
  final Color snlNumberHalo;

  /// Snake body colours, used in turn.
  final List<Color> snlSnakes;

  const BoardSkin({
    this.chrome,
    this.tableTop,
    this.tableBottom,
    this.palette,
    required this.surface,
    this.playerFillOpacity = 1,
    required this.ludoTrack,
    required this.ludoLine,
    required this.ludoSafeFill,
    required this.ludoSafeStar,
    required this.ludoYardBox,
    required this.ludoArrow,
    required this.ludoMedallion,
    required this.ludoMedallionRing,
    required this.ludoMedallionStar,
    required this.ludoShadow,
    required this.ludoEdge,
    this.playerToneTarget = Colors.black,
    this.playerToneAmount = 0,
    required this.snlCellLight,
    required this.snlCellDark,
    required this.snlCellLine,
    required this.snlStartFill,
    required this.snlFinishFill,
    required this.snlStartText,
    required this.snlFinishText,
    required this.snlNumber,
    required this.snlNumberHalo,
    required this.snlSnakes,
  });

  /// The F12 vivid look and the original S&L board, colour for colour.
  static const BoardSkin classic = BoardSkin(
    surface: BoardSurface.card,
    ludoTrack: Color(0x99FFFFFF),
    ludoLine: Color(0xFFDCCBA4),
    ludoSafeFill: Color(0xB3F3DFAE),
    ludoSafeStar: Color(0xFFC79A3B),
    ludoYardBox: Color(0xEBFFFFFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFFFFFF),
    ludoMedallionRing: Color(0xFFE0B13A),
    ludoMedallionStar: Color(0xFFF2B705),
    ludoShadow: Color(0x2E3A342B),
    ludoEdge: Color(0x22000000),
    snlCellLight: Color(0xBFFFFFFF),
    snlCellDark: Color(0x66EAD9B0),
    snlCellLine: Color(0xFFE2D3B0),
    snlStartFill: Color(0xFFCDECCB),
    snlFinishFill: Color(0xFFFCE7A1),
    snlStartText: Color(0xFF2E7D32),
    snlFinishText: Color(0xFF9A7D00),
    snlNumber: Color(0xDD000000),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlSnakes: [
      Color(0xFF43A047),
      Color(0xFF00897B),
      Color(0xFF8E24AA),
      Color(0xFFF4511E),
      Color(0xFF3949AB),
      Color(0xFFD81B60),
    ],
  );

  /// Classic as it paints in dark mode: warm charcoal track, dark yard
  /// boxes, player colours sat down a touch.
  static const BoardSkin classicNight = BoardSkin(
    surface: BoardSurface.cardNight,
    ludoTrack: Color(0x99332D25),
    ludoLine: Color(0xFF4A4236),
    ludoSafeFill: Color(0xB3463D2E),
    ludoSafeStar: Color(0xFFB79C63),
    ludoYardBox: Color(0xE6221E19),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFF221E19),
    ludoMedallionRing: Color(0xFFE0B13A),
    ludoMedallionStar: Color(0xFFF2B705),
    ludoShadow: Color(0x80000000),
    ludoEdge: Color(0x1FFFFFFF),
    playerToneAmount: 0.16,
    snlCellLight: Color(0x99383127),
    snlCellDark: Color(0x801E1A15),
    snlCellLine: Color(0xFF453D31),
    snlStartFill: Color(0xFF24452A),
    snlFinishFill: Color(0xFF574816),
    snlStartText: Color(0xFF9BDDA0),
    snlFinishText: Color(0xFFF2CF5B),
    snlNumber: Color(0xDDF2ECDD),
    snlNumberHalo: Color(0xCC1E1B16),
    snlSnakes: [
      Color(0xFF4CAF50),
      Color(0xFF26A69A),
      Color(0xFFAB47BC),
      Color(0xFFFF7043),
      Color(0xFF5C6BC0),
      Color(0xFFEC407A),
    ],
  );

  /// Warm maple track and earthy yards on a wooden table. Light screen.
  static const BoardSkin wood = BoardSkin(
    chrome: Brightness.light,
    tableTop: Color(0xFFF1DFC0),
    tableBottom: Color(0xFFC99A64),
    surface: BoardSurface.planks,
    playerFillOpacity: 0.8,
    ludoTrack: Color(0x8CFFEFD2),
    ludoLine: Color(0xCC8A5A2C),
    ludoSafeFill: Color(0x99E2B878),
    ludoSafeStar: Color(0xFF7A4A1E),
    ludoYardBox: Color(0xA6FFF1D8),
    ludoArrow: Color(0xFFFFF6E6),
    ludoMedallion: Color(0xFFFAEFDA),
    ludoMedallionRing: Color(0xFF8A5626),
    ludoMedallionStar: Color(0xFFB5763A),
    ludoShadow: Color(0x4D5A3A1C),
    ludoEdge: Color(0x408A5626),
    playerToneTarget: Color(0xFF6B4423),
    playerToneAmount: 0.2,
    snlCellLight: Color(0xA6FFF0D4),
    snlCellDark: Color(0x33E8C48C),
    snlCellLine: Color(0x998A5A2C),
    snlStartFill: Color(0xFFD5E3B4),
    snlFinishFill: Color(0xFFF5D68A),
    snlStartText: Color(0xFF4E7A27),
    snlFinishText: Color(0xFF8A6100),
    snlNumber: Color(0xDD4A2F17),
    snlNumberHalo: Color(0xCCFFF6E6),
    snlSnakes: [
      Color(0xFF558B2F),
      Color(0xFF00796B),
      Color(0xFF7B1FA2),
      Color(0xFFE64A19),
      Color(0xFF303F9F),
      Color(0xFFC2185B),
    ],
  );

  /// Navy track, cyan lines and stars, glowing snakes. Always a dark screen,
  /// with indigo-violet panels (F15 pick "C · Violet").
  static const BoardSkin neon = BoardSkin(
    chrome: Brightness.dark,
    tableTop: Color(0xFF1B2140),
    tableBottom: Color(0xFF0A0D1C),
    palette: AppPalette.neon,
    surface: BoardSurface.circuit,
    playerFillOpacity: 0.8,
    ludoTrack: Color(0x80101630),
    ludoLine: Color(0xB33E57A8),
    ludoSafeFill: Color(0x805FD3F3),
    ludoSafeStar: Color(0xFFE6FBFF),
    ludoYardBox: Color(0xA60B1022),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFF0E1324),
    ludoMedallionRing: Color(0xFF5FD3F3),
    ludoMedallionStar: Color(0xFFFFD84D),
    ludoShadow: Color(0x99000000),
    ludoEdge: Color(0x665FD3F3),
    snlCellLight: Color(0x99161C38),
    snlCellDark: Color(0x4D2A3468),
    snlCellLine: Color(0x995A74C8),
    snlStartFill: Color(0xFF0F3D35),
    snlFinishFill: Color(0xFF3F3612),
    snlStartText: Color(0xFF4DF0B0),
    snlFinishText: Color(0xFFFFD84D),
    snlNumber: Color(0xE6DDE6FF),
    snlNumberHalo: Color(0xCC0A0D1C),
    snlSnakes: [
      Color(0xFF39E07A),
      Color(0xFF00D5EE),
      Color(0xFFC85CFF),
      Color(0xFFFF7A2E),
      Color(0xFF6C7BFF),
      Color(0xFFFF3D8B),
    ],
  );

  /// Pastel pink track, softened player colours. Light screen.
  static const BoardSkin candy = BoardSkin(
    chrome: Brightness.light,
    tableTop: Color(0xFFFFF2F8),
    tableBottom: Color(0xFFF4D2E3),
    surface: BoardSurface.icing,
    playerFillOpacity: 0.86,
    ludoTrack: Color(0xA6FFFFFF),
    ludoLine: Color(0xCCF2A3C4),
    ludoSafeFill: Color(0xB3FFD3E4),
    ludoSafeStar: Color(0xFFE0558F),
    ludoYardBox: Color(0xB8FFFFFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFFFFFF),
    ludoMedallionRing: Color(0xFFF39AC0),
    ludoMedallionStar: Color(0xFFFFB347),
    ludoShadow: Color(0x335A3550),
    ludoEdge: Color(0x26C05A8A),
    playerToneTarget: Color(0xFFFFFFFF),
    playerToneAmount: 0.28,
    snlCellLight: Color(0xC7FFFFFF),
    snlCellDark: Color(0x73FFE3EE),
    snlCellLine: Color(0xB3F2A3C4),
    snlStartFill: Color(0xFFD6F5E3),
    snlFinishFill: Color(0xFFFFF0BF),
    snlStartText: Color(0xFF3BA776),
    snlFinishText: Color(0xFFC48A00),
    snlNumber: Color(0xCC5A3550),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlSnakes: [
      Color(0xFF66BB6A),
      Color(0xFF4DB6AC),
      Color(0xFFBA68C8),
      Color(0xFFFF8A65),
      Color(0xFF7986CB),
      Color(0xFFF06292),
    ],
  );

  /// Pale aqua track on a sea-blue table. Light screen.
  static const BoardSkin ocean = BoardSkin(
    chrome: Brightness.light,
    tableTop: Color(0xFFE3F4F9),
    tableBottom: Color(0xFF9CCFE0),
    surface: BoardSurface.sea,
    playerFillOpacity: 0.88,
    ludoTrack: Color(0x73F4FDFF),
    ludoLine: Color(0xCCFFFFFF),
    ludoSafeFill: Color(0x99FFF0B8),
    ludoSafeStar: Color(0xFF0B6E96),
    ludoYardBox: Color(0x80F4FDFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFAFEFF),
    ludoMedallionRing: Color(0xFF2B8BB0),
    ludoMedallionStar: Color(0xFFFFC23D),
    ludoShadow: Color(0x400B3C5D),
    ludoEdge: Color(0x332B8BB0),
    playerToneTarget: Color(0xFF0B3C5D),
    playerToneAmount: 0.1,
    snlCellLight: Color(0x99F4FDFF),
    snlCellDark: Color(0x33DDF6FB),
    snlCellLine: Color(0x99FFFFFF),
    snlStartFill: Color(0xFFC9F0DC),
    snlFinishFill: Color(0xFFFFEDAD),
    snlStartText: Color(0xFF2E8B57),
    snlFinishText: Color(0xFF9A7400),
    snlNumber: Color(0xDD0B3C5D),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlSnakes: [
      Color(0xFF2E9D5B),
      Color(0xFF00838F),
      Color(0xFF8E24AA),
      Color(0xFFFF7043),
      Color(0xFF3949AB),
      Color(0xFFD81B60),
    ],
  );

  /// [base] (a player colour) as this skin paints it on the board's fills.
  Color tonePlayer(Color base) => playerToneAmount == 0
      ? base
      : Color.lerp(base, playerToneTarget, playerToneAmount)!;

  @override
  BoardSkin copyWith() => this;

  /// Skins swap whole, not blend: a half-way mix of two boards' colours is
  /// never a look anyone chose. (Theme animations call this mid-switch.)
  @override
  BoardSkin lerp(ThemeExtension<BoardSkin>? other, double t) {
    if (other is! BoardSkin) return this;
    return t < 0.5 ? this : other;
  }
}

/// `context.boardSkin` → the active [BoardSkin] (classic if the theme has
/// none, e.g. in a bare test `MaterialApp`).
extension BoardSkinX on BuildContext {
  BoardSkin get boardSkin =>
      Theme.of(this).extension<BoardSkin>() ?? BoardSkin.classic;
}
