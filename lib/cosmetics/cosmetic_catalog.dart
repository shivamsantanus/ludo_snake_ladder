import 'package:flutter/material.dart';

import '../theme/board_skin.dart';
import 'token_skin.dart';

/// What a cosmetic item changes. F1 shipped [board], F2 [token] and
/// [highlight]; dice come in F10.
enum CosmeticType { board, token, dice, highlight }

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

/// A board theme: the [BoardSkin] both game boards paint with (plus the game
/// screens' table). [darkSkin], when set, replaces [skin] while the app is in
/// dark mode, so one item can look right in both.
///
/// [highlightId] is the theme's own "ready to move" highlight, used while the
/// player leaves the highlight on "Match theme".
@immutable
class BoardThemeItem extends CosmeticItem {
  final BoardSkin skin;
  final BoardSkin? darkSkin;
  final String highlightId;

  const BoardThemeItem({
    required super.id,
    required super.name,
    required this.skin,
    this.darkSkin,
    this.highlightId = CosmeticCatalog.defaultHighlightId,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.board);

  /// The skin to paint with when the app is in [brightness].
  BoardSkin skinFor(Brightness brightness) =>
      brightness == Brightness.dark ? (darkSkin ?? skin) : skin;
}

/// A token style: how both boards draw a player's piece.
@immutable
class TokenStyleItem extends CosmeticItem {
  final TokenStyle style;

  const TokenStyleItem({
    required super.id,
    required super.name,
    required this.style,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.token);
}

/// A "ready to move" highlight for Ludo tokens.
@immutable
class HighlightItem extends CosmeticItem {
  final TokenHighlight highlight;

  const HighlightItem({
    required super.id,
    required super.name,
    required this.highlight,
    super.unlock,
    super.price,
  }) : super(type: CosmeticType.highlight);
}

/// Every cosmetic the app knows about. Data only: the Settings picker (and the
/// F11 shop after it) just lists these.
class CosmeticCatalog {
  CosmeticCatalog._();

  static const String defaultBoardId = 'classic';
  static const String defaultTokenId = 'glossy';
  static const String defaultHighlightId = 'lift';

  static const List<BoardThemeItem> boards = [
    BoardThemeItem(
      id: 'classic',
      name: 'Classic',
      skin: BoardSkin.classic,
      darkSkin: BoardSkin.classicNight,
      highlightId: 'lift',
    ),
    BoardThemeItem(
        id: 'wood', name: 'Wood', skin: BoardSkin.wood, highlightId: 'dashed'),
    BoardThemeItem(
        id: 'neon', name: 'Neon', skin: BoardSkin.neon, highlightId: 'glow'),
    BoardThemeItem(
        id: 'candy',
        name: 'Candy',
        skin: BoardSkin.candy,
        highlightId: 'pointer'),
    BoardThemeItem(
        id: 'ocean', name: 'Ocean', skin: BoardSkin.ocean, highlightId: 'ping'),
  ];

  static const List<TokenStyleItem> tokens = [
    TokenStyleItem(id: 'glossy', name: 'Classic', style: TokenStyle.classic),
  ];

  static const List<HighlightItem> highlights = [
    HighlightItem(id: 'lift', name: 'Lift', highlight: TokenHighlight.lift),
    HighlightItem(
        id: 'dashed', name: 'Dashed ring', highlight: TokenHighlight.dashed),
    HighlightItem(id: 'glow', name: 'Glow', highlight: TokenHighlight.glow),
    HighlightItem(id: 'sweep', name: 'Sweep', highlight: TokenHighlight.sweep),
    HighlightItem(id: 'ping', name: 'Ping', highlight: TokenHighlight.ping),
    HighlightItem(
        id: 'pointer', name: 'Pointer', highlight: TokenHighlight.pointer),
  ];

  /// All items of every type.
  static List<CosmeticItem> get all => [...boards, ...tokens, ...highlights];

  /// Whether [id] names a board theme in the catalog.
  static bool hasBoard(String? id) => boards.any((b) => b.id == id);

  /// The board theme with [id]; the default for an unknown or removed id.
  static BoardThemeItem board(String? id) => boards.firstWhere(
        (b) => b.id == id,
        orElse: () => boards.firstWhere((b) => b.id == defaultBoardId),
      );

  /// Whether [id] names a token style in the catalog.
  static bool hasToken(String? id) => tokens.any((t) => t.id == id);

  /// The token style with [id]; the default for an unknown or removed id.
  static TokenStyleItem token(String? id) => tokens.firstWhere(
        (t) => t.id == id,
        orElse: () => tokens.firstWhere((t) => t.id == defaultTokenId),
      );

  /// Whether [id] names a highlight in the catalog.
  static bool hasHighlight(String? id) => highlights.any((h) => h.id == id);

  /// The highlight with [id]; the default for an unknown or removed id.
  static HighlightItem highlight(String? id) => highlights.firstWhere(
        (h) => h.id == id,
        orElse: () => highlights.firstWhere((h) => h.id == defaultHighlightId),
      );
}
