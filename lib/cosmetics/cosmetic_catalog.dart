import 'package:flutter/material.dart';

import '../theme/board_skin.dart';
import 'backdrops.dart';
import 'board_look.dart';
import 'dice_styles.dart';
import 'token_skin.dart';
import 'token_styles.dart';

/// What a cosmetic item changes. A [board] theme is the whole game look
/// (board, token design, "ready to move" animation, dice); the player picks
/// only themes, not their parts. A [backdrop] is the one exception (user,
/// F17): the background behind the game screens, picked on its own.
enum CosmeticType { board, backdrop }

/// How an item is unlocked (F11). [free] items are always owned; [coins]
/// items are bought in the Customize shop for [CosmeticItem.price] coins;
/// [ad] items need [CosmeticItem.price] rewarded ads, which arrive in F7, so
/// until then they show their count and stay locked.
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

  /// Whether every player owns it from the start.
  bool get isFree => unlock == CosmeticUnlock.free;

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
/// * [look]: the Snakes & Ladders pieces, and both games' small effects on a
///   hit or a climb. (The boards' surface and frame are on [skin].)
@immutable
class BoardThemeItem extends CosmeticItem {
  final BoardSkin skin;
  final BoardSkin? darkSkin;
  final TokenStyle tokenStyle;
  final TokenHighlight highlight;
  final DiceStyle diceStyle;
  final BoardLook look;

  const BoardThemeItem({
    required super.id,
    required super.name,
    required this.skin,
    this.darkSkin,
    this.tokenStyle = TokenStyle.classic,
    this.highlight = TokenHighlight.lift,
    this.diceStyle = DiceStyle.bevel,
    this.look = BoardLook.classic,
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

/// A backdrop for the game screens (F17), chosen apart from the theme.
@immutable
class BackdropItem extends CosmeticItem {
  final BackdropSkin skin;

  const BackdropItem({
    required super.id,
    required super.name,
    required this.skin,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.backdrop);
}

/// Every cosmetic the app knows about. Data only: the Customize shop (F11)
/// lists these, and the wallet decides which are owned.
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
      look: BoardLook.classic,
    ),
    BoardThemeItem(
      id: 'wood',
      name: 'Wood',
      skin: BoardSkin.wood,
      tokenStyle: TokenStyle.classic,
      highlight: TokenHighlight.dashed,
      diceStyle: DiceStyle.stained,
      look: BoardLook.wood,
      unlock: CosmeticUnlock.coins,
      price: 150,
    ),
    BoardThemeItem(
      id: 'neon',
      name: 'Neon',
      skin: BoardSkin.neon,
      tokenStyle: NeonTokenStyle(),
      highlight: TokenHighlight.glow,
      diceStyle: DiceStyle.tubes,
      look: BoardLook.neon,
      unlock: CosmeticUnlock.coins,
      price: 400,
    ),
    BoardThemeItem(
      id: 'candy',
      name: 'Candy',
      skin: BoardSkin.candy,
      tokenStyle: GemTokenStyle(),
      highlight: TokenHighlight.dashed,
      diceStyle: DiceStyle.striped,
      look: BoardLook.candy,
      unlock: CosmeticUnlock.coins,
      price: 250,
    ),
    BoardThemeItem(
      id: 'ocean',
      name: 'Ocean',
      skin: BoardSkin.ocean,
      tokenStyle: TokenStyle.classic,
      highlight: TokenHighlight.ping,
      diceStyle: DiceStyle.pearl,
      look: BoardLook.ocean,
      unlock: CosmeticUnlock.coins,
      price: 300,
    ),
  ];

  /// The backdrop a new player starts with. Not yet confirmed by the user
  /// (the plan suggested doodles); changing it is this one line.
  static const String defaultBackdropId = 'bg-doodles';

  /// Every backdrop from the approved round-3 mockups, plus "None" (the
  /// plain paper, or the theme's own table). Each paints a light and a dark
  /// rendering; walnut and felt also turn the game screens' panels dark so
  /// their ink stays readable.
  static const List<BackdropItem> backdrops = [
    BackdropItem(id: 'bg-none', name: 'None', skin: BackdropSkin.plain),
    BackdropItem(
      id: 'bg-oak',
      name: 'Oak table',
      skin: BackdropSkin(pattern: BackdropPattern.oak),
    ),
    BackdropItem(
      id: 'bg-walnut',
      name: 'Walnut',
      skin: BackdropSkin(
          pattern: BackdropPattern.walnut, chrome: Brightness.dark),
      unlock: CosmeticUnlock.coins,
      price: 75,
    ),
    BackdropItem(
      id: 'bg-maple',
      name: 'Maple planks',
      skin: BackdropSkin(pattern: BackdropPattern.maple),
      unlock: CosmeticUnlock.coins,
      price: 50,
    ),
    BackdropItem(
      id: 'bg-felt',
      name: 'Green felt',
      skin:
          BackdropSkin(pattern: BackdropPattern.felt, chrome: Brightness.dark),
      unlock: CosmeticUnlock.coins,
      price: 75,
    ),
    BackdropItem(
      id: 'bg-doodles',
      name: 'Doodles',
      skin: BackdropSkin.standard,
    ),
    BackdropItem(
      id: 'bg-doodles-dense',
      name: 'Dense doodles',
      skin: BackdropSkin(pattern: BackdropPattern.doodlesDense),
      unlock: CosmeticUnlock.coins,
      price: 50,
    ),
    BackdropItem(
      id: 'bg-doodles-colour',
      name: 'Colour doodles',
      skin: BackdropSkin(pattern: BackdropPattern.doodlesColour),
      unlock: CosmeticUnlock.coins,
      price: 75,
    ),
    BackdropItem(
      id: 'bg-doodles-oak',
      name: 'Doodles on oak',
      skin: BackdropSkin(pattern: BackdropPattern.doodlesOak),
      unlock: CosmeticUnlock.coins,
      price: 75,
    ),
    BackdropItem(
      id: 'bg-doodles-big',
      name: 'Big doodles',
      skin: BackdropSkin(pattern: BackdropPattern.doodlesBig),
      unlock: CosmeticUnlock.coins,
      price: 50,
    ),
    BackdropItem(
      id: 'bg-constellation',
      name: 'Constellation',
      skin: BackdropSkin(pattern: BackdropPattern.constellation),
      unlock: CosmeticUnlock.ad,
      price: 3,
    ),
    BackdropItem(
      id: 'bg-chalk',
      name: 'Chalk',
      skin: BackdropSkin(pattern: BackdropPattern.chalk),
      unlock: CosmeticUnlock.ad,
      price: 3,
    ),
  ];

  /// All items of every type.
  static List<CosmeticItem> get all => [...boards, ...backdrops];

  /// The item with [id] of any type, or null for an unknown id.
  static CosmeticItem? item(String? id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Whether [id] names a board theme in the catalog.
  static bool hasBoard(String? id) => boards.any((b) => b.id == id);

  /// The board theme with [id]; the default for an unknown or removed id.
  static BoardThemeItem board(String? id) => boards.firstWhere(
        (b) => b.id == id,
        orElse: () => boards.firstWhere((b) => b.id == defaultBoardId),
      );

  /// Whether [id] names a backdrop in the catalog.
  static bool hasBackdrop(String? id) => backdrops.any((b) => b.id == id);

  /// The backdrop with [id]; the default for an unknown or removed id.
  static BackdropItem backdrop(String? id) => backdrops.firstWhere(
        (b) => b.id == id,
        orElse: () => backdrops.firstWhere((b) => b.id == defaultBackdropId),
      );
}
