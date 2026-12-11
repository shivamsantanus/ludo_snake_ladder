import 'package:flutter/material.dart';

import '../theme/board_skin.dart';
import 'dice_styles.dart';
import 'token_skin.dart';
import 'token_styles.dart';

/// What a cosmetic item changes. A [board] theme is the whole game look
/// (board, token design, "ready to move" animation, dice); the player picks
/// only themes, so it's the only type for now.
enum CosmeticType { board }

/// How an item is unlocked. Everything is [free] until F11 adds the wallet;
/// [coins] / [ad] are reserved for it.
enum CosmeticUnlock { free, coins, ad }

/// One entry in the [CosmeticCatalog]. Preferences store the equipped item's
/// [id] per [type], never raw colours, so an item can be restyled (or locked
/// later) without migrating saved settings. Never reuse or rename an id, and
/// keep ids unique across ALL types (F11's owned-items list is one set).
@immutable
class CosmeticItem {
  final String id;
  final CosmeticType type;
  final String name;
  final CosmeticUnlock unlock;

  /// Coins to buy it ([CosmeticUnlock.coins]) or ads to watch
  /// ([CosmeticUnlock.ad]); 0 for free items.
  final int price;

  const CosmeticItem({
    required this.id,
    required this.type,
    required this.name,
    this.unlock = CosmeticUnlock.free,
    this.price = 0,
  });
}

/// A theme: the player picks only this, and it sets the whole game look.
///
/// * [skin]: the [BoardSkin] both game boards paint with (plus the game
///   screens' table). [darkSkin], when set, replaces it while the app is in
///   dark mode, so one item can look right in both.
/// * [tokenStyle]: how both boards draw the players' pieces.
/// * [highlight]: how a Ludo token that can move this turn is marked.
/// * [diceStyle]: how the die on both game screens looks.
@immutable
class BoardThemeItem extends CosmeticItem {
  final BoardSkin skin;
  final BoardSkin? darkSkin;
  final TokenStyle tokenStyle;
  final TokenHighlight highlight;
  final DiceStyle diceStyle;

  const BoardThemeItem({
    required super.id,
    required super.name,
    required this.skin,
    this.darkSkin,
    this.tokenStyle = TokenStyle.classic,
    this.highlight = TokenHighlight.lift,
    this.diceStyle = DiceStyle.bevel,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.board);

  /// The skin to paint with when the app is in [brightness].
  BoardSkin skinFor(Brightness brightness) =>
      brightness == Brightness.dark ? (darkSkin ?? skin) : skin;

  /// The theme's pieces: its token style and highlight.
  TokenSkin get tokenSkin =>
      TokenSkin(style: tokenStyle, highlight: highlight);

  /// The theme's dice.
  DiceSkin get diceSkin => DiceSkin(style: diceStyle);
}

/// Every cosmetic the app knows about. Data only: the Settings picker (and the
/// F11 shop after it) just lists these.
class CosmeticCatalog {
  CosmeticCatalog._();

  static const String defaultBoardId = 'classic';

  static const List<BoardThemeItem> boards = [
    BoardThemeItem(
      id: 'classic',
      name: 'Classic',
      skin: BoardSkin.classic,
      darkSkin: BoardSkin.classicNight,
      tokenStyle: TokenStyle.classic,
      highlight: TokenHighlight.lift,
      diceStyle: DiceStyle.bevel,
    ),
    BoardThemeItem(
      id: 'wood',
      name: 'Wood',
      skin: BoardSkin.wood,
      tokenStyle: TokenStyle.classic,
      highlight: TokenHighlight.dashed,
      diceStyle: DiceStyle.stained,
    ),
    BoardThemeItem(
      id: 'neon',
      name: 'Neon',
      skin: BoardSkin.neon,
      tokenStyle: NeonTokenStyle(),
      highlight: TokenHighlight.glow,
      diceStyle: DiceStyle.tubes,
    ),
    BoardThemeItem(
      id: 'candy',
      name: 'Candy',
      skin: BoardSkin.candy,
      tokenStyle: GemTokenStyle(),
      highlight: TokenHighlight.pointer,
      diceStyle: DiceStyle.striped,
    ),
    BoardThemeItem(
      id: 'ocean',
      name: 'Ocean',
      skin: BoardSkin.ocean,
      tokenStyle: TokenStyle.classic,
      highlight: TokenHighlight.ping,
      diceStyle: DiceStyle.pearl,
    ),
  ];

  /// All items of every type.
  static List<CosmeticItem> get all => [...boards];

  /// Whether [id] names a board theme in the catalog.
  static bool hasBoard(String? id) => boards.any((b) => b.id == id);

  /// The board theme with [id]; the default for an unknown or removed id.
  static BoardThemeItem board(String? id) => boards.firstWhere(
        (b) => b.id == id,
        orElse: () => boards.firstWhere((b) => b.id == defaultBoardId),
      );
}
