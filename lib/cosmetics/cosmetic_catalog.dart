import 'package:flutter/material.dart';

import '../theme/board_skin.dart';

/// What a cosmetic item changes. F1 ships [board]; tokens/highlights come in
/// F2 and dice in F10.
enum CosmeticType { board, token, dice, highlight }

/// How an item is unlocked. Everything is [free] until F11 adds the wallet;
/// [coins] / [ad] are reserved for it.
enum CosmeticUnlock { free, coins, ad }

/// One entry in the [CosmeticCatalog]. Preferences store the equipped item's
/// [id] per [type], never raw colours, so an item can be restyled (or locked
/// later) without migrating saved settings. Never reuse or rename an id.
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

/// A board theme: the [BoardSkin] both game boards paint with (plus the game
/// screens' table). [darkSkin], when set, replaces [skin] while the app is in
/// dark mode, so one item can look right in both.
@immutable
class BoardThemeItem extends CosmeticItem {
  final BoardSkin skin;
  final BoardSkin? darkSkin;

  const BoardThemeItem({
    required super.id,
    required super.name,
    required this.skin,
    this.darkSkin,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.board);

  /// The skin to paint with when the app is in [brightness].
  BoardSkin skinFor(Brightness brightness) =>
      brightness == Brightness.dark ? (darkSkin ?? skin) : skin;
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
    ),
    BoardThemeItem(id: 'wood', name: 'Wood', skin: BoardSkin.wood),
    BoardThemeItem(id: 'neon', name: 'Neon', skin: BoardSkin.neon),
    BoardThemeItem(id: 'candy', name: 'Candy', skin: BoardSkin.candy),
    BoardThemeItem(id: 'ocean', name: 'Ocean', skin: BoardSkin.ocean),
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
