import 'package:flutter/material.dart';

import 'app_theme.dart' show AppPalette;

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
  final Color snlLadderRail;
  final Color snlLadderRung;
  final Color snlLadderShadow;

  /// Snake body colours, used in turn.
  final List<Color> snlSnakes;

  const BoardSkin({
    this.chrome,
    this.tableTop,
    this.tableBottom,
    this.palette,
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
    required this.snlLadderRail,
    required this.snlLadderRung,
    required this.snlLadderShadow,
    required this.snlSnakes,
  });

  /// The F12 vivid look and the original S&L board, colour for colour.
  static const BoardSkin classic = BoardSkin(
    ludoTrack: Color(0xFFFFFFFF),
    ludoLine: Color(0xFFDCD3C1),
    ludoSafeFill: Color(0xFFF1EADB),
    ludoSafeStar: Color(0xFFB3A68C),
    ludoYardBox: Color(0xFFFFFFFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFFFFFF),
    ludoMedallionRing: Color(0xFFE0B13A),
    ludoMedallionStar: Color(0xFFF2B705),
    ludoShadow: Color(0x2E3A342B),
    ludoEdge: Color(0x22000000),
    snlCellLight: Color(0xFFFDFBF4),
    snlCellDark: Color(0xFFEFEADB),
    snlCellLine: Color(0xFFE0E0E0),
    snlStartFill: Color(0xFFCDECCB),
    snlFinishFill: Color(0xFFFCE7A1),
    snlStartText: Color(0xFF2E7D32),
    snlFinishText: Color(0xFF9A7D00),
    snlNumber: Color(0xDD000000),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlLadderRail: Color(0xFF8D6E63),
    snlLadderRung: Color(0xFFBCAAA4),
    snlLadderShadow: Color(0x26000000),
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
    ludoTrack: Color(0xFF2B2721),
    ludoLine: Color(0xFF423B31),
    ludoSafeFill: Color(0xFF39332A),
    ludoSafeStar: Color(0xFF9A8E78),
    ludoYardBox: Color(0xFF221E19),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFF221E19),
    ludoMedallionRing: Color(0xFFE0B13A),
    ludoMedallionStar: Color(0xFFF2B705),
    ludoShadow: Color(0x80000000),
    ludoEdge: Color(0x1FFFFFFF),
    playerToneAmount: 0.16,
    snlCellLight: Color(0xFF2E2A23),
    snlCellDark: Color(0xFF26221C),
    snlCellLine: Color(0xFF3D362C),
    snlStartFill: Color(0xFF24452A),
    snlFinishFill: Color(0xFF574816),
    snlStartText: Color(0xFF9BDDA0),
    snlFinishText: Color(0xFFF2CF5B),
    snlNumber: Color(0xDDF2ECDD),
    snlNumberHalo: Color(0xCC1E1B16),
    snlLadderRail: Color(0xFFB8957D),
    snlLadderRung: Color(0xFF85705F),
    snlLadderShadow: Color(0x59000000),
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
    ludoTrack: Color(0xFFF6E7CB),
    ludoLine: Color(0xFFCBA77A),
    ludoSafeFill: Color(0xFFE8CFA2),
    ludoSafeStar: Color(0xFF9C7448),
    ludoYardBox: Color(0xFFFAEFDA),
    ludoArrow: Color(0xFFFFF6E6),
    ludoMedallion: Color(0xFFFAEFDA),
    ludoMedallionRing: Color(0xFF8A5626),
    ludoMedallionStar: Color(0xFFB5763A),
    ludoShadow: Color(0x4D5A3A1C),
    ludoEdge: Color(0x408A5626),
    playerToneTarget: Color(0xFF6B4423),
    playerToneAmount: 0.2,
    snlCellLight: Color(0xFFF7E8CC),
    snlCellDark: Color(0xFFEBD3A9),
    snlCellLine: Color(0xFFD1B185),
    snlStartFill: Color(0xFFD5E3B4),
    snlFinishFill: Color(0xFFF5D68A),
    snlStartText: Color(0xFF4E7A27),
    snlFinishText: Color(0xFF8A6100),
    snlNumber: Color(0xDD4A2F17),
    snlNumberHalo: Color(0xCCFFF6E6),
    snlLadderRail: Color(0xFF6B4423),
    snlLadderRung: Color(0xFFA77B4E),
    snlLadderShadow: Color(0x335A3A1C),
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
    ludoTrack: Color(0xFF141A2E),
    ludoLine: Color(0xFF2B3866),
    ludoSafeFill: Color(0xFF1D2547),
    ludoSafeStar: Color(0xFF5FD3F3),
    ludoYardBox: Color(0xFF0E1324),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFF0E1324),
    ludoMedallionRing: Color(0xFF5FD3F3),
    ludoMedallionStar: Color(0xFFFFD84D),
    ludoShadow: Color(0x99000000),
    ludoEdge: Color(0x665FD3F3),
    snlCellLight: Color(0xFF161C33),
    snlCellDark: Color(0xFF1D2442),
    snlCellLine: Color(0xFF2B3866),
    snlStartFill: Color(0xFF0F3D35),
    snlFinishFill: Color(0xFF3F3612),
    snlStartText: Color(0xFF4DF0B0),
    snlFinishText: Color(0xFFFFD84D),
    snlNumber: Color(0xE6DDE6FF),
    snlNumberHalo: Color(0xCC0A0D1C),
    snlLadderRail: Color(0xFF5FD3F3),
    snlLadderRung: Color(0xFF3A86A0),
    snlLadderShadow: Color(0x66000000),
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
    ludoTrack: Color(0xFFFFF8FB),
    ludoLine: Color(0xFFF0D2E1),
    ludoSafeFill: Color(0xFFFBE2EE),
    ludoSafeStar: Color(0xFFE48AB4),
    ludoYardBox: Color(0xFFFFFFFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFFFFFF),
    ludoMedallionRing: Color(0xFFF39AC0),
    ludoMedallionStar: Color(0xFFFFB347),
    ludoShadow: Color(0x335A3550),
    ludoEdge: Color(0x26C05A8A),
    playerToneTarget: Color(0xFFFFFFFF),
    playerToneAmount: 0.28,
    snlCellLight: Color(0xFFFFF8FB),
    snlCellDark: Color(0xFFFBE6F0),
    snlCellLine: Color(0xFFF0D2E1),
    snlStartFill: Color(0xFFD6F5E3),
    snlFinishFill: Color(0xFFFFF0BF),
    snlStartText: Color(0xFF3BA776),
    snlFinishText: Color(0xFFC48A00),
    snlNumber: Color(0xCC5A3550),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlLadderRail: Color(0xFFC98BB0),
    snlLadderRung: Color(0xFFF0C6DB),
    snlLadderShadow: Color(0x1F5A3550),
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
    ludoTrack: Color(0xFFF4FBFD),
    ludoLine: Color(0xFFBEDCE6),
    ludoSafeFill: Color(0xFFDDEFF5),
    ludoSafeStar: Color(0xFF5EA3B8),
    ludoYardBox: Color(0xFFFAFEFF),
    ludoArrow: Color(0xFFFFFFFF),
    ludoMedallion: Color(0xFFFAFEFF),
    ludoMedallionRing: Color(0xFF2B8BB0),
    ludoMedallionStar: Color(0xFFFFC23D),
    ludoShadow: Color(0x400B3C5D),
    ludoEdge: Color(0x332B8BB0),
    playerToneTarget: Color(0xFF0B3C5D),
    playerToneAmount: 0.1,
    snlCellLight: Color(0xFFF4FBFD),
    snlCellDark: Color(0xFFDFF0F6),
    snlCellLine: Color(0xFFC2DDE6),
    snlStartFill: Color(0xFFC9F0DC),
    snlFinishFill: Color(0xFFFFEDAD),
    snlStartText: Color(0xFF2E8B57),
    snlFinishText: Color(0xFF9A7400),
    snlNumber: Color(0xDD0B3C5D),
    snlNumberHalo: Color(0xE6FFFFFF),
    snlLadderRail: Color(0xFF8A6A4A),
    snlLadderRung: Color(0xFFC9AE8E),
    snlLadderShadow: Color(0x260B3C5D),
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
