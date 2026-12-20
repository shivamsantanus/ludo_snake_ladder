import 'package:flutter/material.dart';

import '../core/settings_controller.dart';
import '../cosmetics/backdrops.dart';
import '../cosmetics/board_theme_preview.dart';
import '../cosmetics/cosmetic_catalog.dart';
import '../cosmetics/dice_styles.dart';
import '../cosmetics/token_previews.dart';
import '../economy/coin_widgets.dart';
import '../economy/reward_rules.dart';
import '../economy/rewarded_offers.dart';
import '../economy/wallet_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/game_dock.dart';

/// The Customize shop (F11): every theme and background, owned or locked.
///
/// Themes sit two a row; tapping one opens its [ThemePreviewScreen] (big
/// board, its pieces, and Equip / Buy). Backgrounds sit three a row; tapping
/// an owned one equips it, a locked one opens the buy sheet. Items saved for
/// rewarded videos (F7) show how many are watched ("▶ 1/3") and open a sheet
/// that plays the next one.
class CustomizeScreen extends StatefulWidget {
  final SettingsController settings;
  final WalletController wallet;

  /// Open on the Backgrounds tab instead of Themes.
  final bool backgrounds;

  const CustomizeScreen({
    super.key,
    required this.settings,
    required this.wallet,
    this.backgrounds = false,
  });

  @override
  State<CustomizeScreen> createState() => _CustomizeScreenState();
}

class _CustomizeScreenState extends State<CustomizeScreen> {
  late bool _backgrounds = widget.backgrounds;

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final wallet = widget.wallet;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, wallet]),
      builder: (context, _) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Customize'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: CoinChip(amount: wallet.coins)),
            ),
          ],
        ),
        body: PaperBackground(
          child: SafeArea(
            child: Column(children: [
              _Tabs(
                backgrounds: _backgrounds,
                onChanged: (v) => setState(() => _backgrounds = v),
              ),
              Expanded(
                child: _backgrounds
                    ? _BackdropGrid(settings: settings, wallet: wallet)
                    : _ThemeGrid(settings: settings, wallet: wallet),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  final bool backgrounds;
  final ValueChanged<bool> onChanged;
  const _Tabs({required this.backgrounds, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tab(String key, String label, bool on, bool value) => Expanded(
          child: Semantics(
            button: true,
            selected: on,
            child: GestureDetector(
              key: ValueKey(key),
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? p.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: on ? kSoftShadow : null,
                ),
                child: Text(label,
                    style: _text(14.5, FontWeight.w800, on ? p.ink : p.inkSoft)),
              ),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.paperDeep,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(children: [
        tab('shop-tab-themes', 'Themes', !backgrounds, false),
        tab('shop-tab-backgrounds', 'Backgrounds', backgrounds, true),
      ]),
    );
  }
}

TextStyle _text(double size, FontWeight weight, Color color) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color);

// ---------------------------------------------------------------------------
// Themes
// ---------------------------------------------------------------------------

class _ThemeGrid extends StatelessWidget {
  final SettingsController settings;
  final WalletController wallet;
  const _ThemeGrid({required this.settings, required this.wallet});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;
    return LayoutBuilder(builder: (context, box) {
      const gap = 12.0;
      final card = (box.maxWidth - 40 - gap) / 2;
      final preview = card - 20;
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          mainAxisExtent: preview + 94,
        ),
        itemCount: CosmeticCatalog.boards.length,
        itemBuilder: (context, i) {
          final item = CosmeticCatalog.boards[i];
          final equipped = item.id == settings.boardThemeId;
          return Semantics(
            button: true,
            selected: equipped,
            label: '${item.name} theme',
            child: GestureDetector(
              key: ValueKey('shop-theme-${item.id}'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ThemePreviewScreen(
                    settings: settings, wallet: wallet, initialId: item.id),
              )),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: equipped ? AppColors.primary : p.surfaceLine,
                      width: equipped ? 2 : 1),
                ),
                child: Column(children: [
                  Stack(children: [
                    BoardThemePreview(
                        skin: item.skinFor(brightness), size: preview),
                    if (!wallet.owns(item.id))
                      const Positioned(
                          right: 6, top: 6, child: _LockBadge(size: 24)),
                  ]),
                  const SizedBox(height: 8),
                  Text(item.name, style: _text(15, FontWeight.w800, p.ink)),
                  const Spacer(),
                  _StatePill(item: item, wallet: wallet, equipped: equipped),
                ]),
              ),
            ),
          );
        },
      );
    });
  }
}

/// One theme big, with its pieces and Equip / Buy (the "B" showcase the user
/// picked, F11). The strip at the bottom flips between themes in place.
class ThemePreviewScreen extends StatefulWidget {
  final SettingsController settings;
  final WalletController wallet;
  final String initialId;

  const ThemePreviewScreen({
    super.key,
    required this.settings,
    required this.wallet,
    required this.initialId,
  });

  @override
  State<ThemePreviewScreen> createState() => _ThemePreviewScreenState();
}

class _ThemePreviewScreenState extends State<ThemePreviewScreen> {
  late String _id = widget.initialId;

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final wallet = widget.wallet;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, wallet]),
      builder: (context, _) {
        final p = context.palette;
        final brightness = Theme.of(context).brightness;
        final item = CosmeticCatalog.board(_id);
        final skin = item.skinFor(brightness);
        final owned = wallet.owns(item.id);
        final equipped = item.id == settings.boardThemeId;
        Widget piece(String key, String label, Widget preview) => Expanded(
              child: Column(
                key: ValueKey(key),
                children: [
                  preview,
                  const SizedBox(height: 3),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(11.5, FontWeight.w600, p.inkSoft)),
                ],
              ),
            );
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: Text(item.name),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(child: CoinChip(amount: wallet.coins)),
              ),
            ],
          ),
          body: PaperBackground(
            child: SafeArea(
              child: LayoutBuilder(builder: (context, box) {
                final hero = (box.maxWidth - 68).clamp(0.0, 300.0);
                final pieceSize = ((box.maxWidth - 68) / 3 - 24)
                    .clamp(48.0, 72.0);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(color: p.surfaceLine),
                      ),
                      child: Column(children: [
                        Stack(children: [
                          BoardThemePreview(skin: skin, size: hero),
                          if (!owned)
                            const Positioned(
                                right: 8, top: 8, child: _LockBadge(size: 30)),
                        ]),
                        const SizedBox(height: 10),
                        Text(item.name,
                            style: _text(22, FontWeight.w900, p.ink)),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            piece(
                              'theme-pieces-tokens',
                              'Tokens',
                              TokenStylePreview(
                                  style: item.tokenStyle,
                                  size: pieceSize,
                                  skin: skin),
                            ),
                            piece(
                              'theme-pieces-highlight',
                              'Ready to move',
                              HighlightPreview(
                                  highlight: item.highlight,
                                  style: item.tokenStyle,
                                  size: pieceSize,
                                  skin: skin),
                            ),
                            piece(
                              'theme-pieces-dice',
                              'Dice',
                              DiceStylePreview(
                                  style: item.diceStyle,
                                  size: pieceSize,
                                  skin: skin),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _ActionButton(
                          item: item,
                          owned: owned,
                          equipped: equipped,
                          onEquip: () => settings.setBoardThemeId(item.id),
                          onBuy: () => showBuySheet(
                            context,
                            item: item,
                            wallet: wallet,
                            preview: BoardThemePreview(skin: skin, size: 84),
                            onBought: () => settings.setBoardThemeId(item.id),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    _ThemeStrip(
                      focus: _id,
                      equippedId: settings.boardThemeId,
                      wallet: wallet,
                      onTap: (id) => setState(() => _id = id),
                    ),
                  ],
                );
              }),
            ),
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  final CosmeticItem item;
  final bool owned;
  final bool equipped;
  final VoidCallback onEquip;
  final VoidCallback onBuy;

  const _ActionButton({
    required this.item,
    required this.owned,
    required this.equipped,
    required this.onEquip,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Widget label;
    VoidCallback? onTap;
    if (equipped) {
      bg = AppColors.primary.withValues(alpha: 0.16);
      label = Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_rounded, color: AppColors.primary, size: 20),
        const SizedBox(width: 6),
        Text('Equipped', style: _text(16, FontWeight.w800, AppColors.primary)),
      ]);
    } else if (owned) {
      bg = AppColors.primary;
      label = Text('Equip', style: _text(16, FontWeight.w800, Colors.white));
      onTap = onEquip;
    } else if (item.unlock == CosmeticUnlock.coins) {
      bg = CoinColors.gold;
      label = Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Buy for ', style: _text(16, FontWeight.w800, CoinColors.onGold)),
        CoinAmount(item.price,
            color: CoinColors.onGold, fontSize: 16, coinSize: 20),
      ]);
      onTap = onBuy;
    } else {
      bg = CoinColors.gold;
      label = Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.smart_display_rounded,
            color: CoinColors.onGold, size: 20),
        const SizedBox(width: 6),
        Text('Unlock · ${WalletScope.of(context)?.adProgress(item.id) ?? 0}'
            '/${item.price} videos',
            style: _text(16, FontWeight.w800, CoinColors.onGold)),
      ]);
      onTap = onBuy;
    }
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        key: const ValueKey('theme-preview-action'),
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadii.buttonRadius,
          ),
          child: label,
        ),
      ),
    );
  }
}

class _ThemeStrip extends StatelessWidget {
  final String focus;
  final String equippedId;
  final WalletController wallet;
  final ValueChanged<String> onTap;

  const _ThemeStrip({
    required this.focus,
    required this.equippedId,
    required this.wallet,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;
    return LayoutBuilder(builder: (context, box) {
      final n = CosmeticCatalog.boards.length;
      final tile = ((box.maxWidth - 8.0 * (n - 1)) / n - 4).clamp(36.0, 72.0);
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final t in CosmeticCatalog.boards)
            GestureDetector(
              key: ValueKey('theme-preview-strip-${t.id}'),
              onTap: () => onTap(t.id),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(tile * 0.24),
                    border: Border.all(
                        color: t.id == focus
                            ? AppColors.primary
                            : Colors.transparent,
                        width: 2),
                  ),
                  child: Stack(clipBehavior: Clip.none, children: [
                    BoardThemePreview(
                        skin: t.skinFor(brightness), size: tile - 8),
                    if (!wallet.owns(t.id))
                      const Positioned(
                          right: 2, top: 2, child: _LockBadge(size: 17)),
                    if (t.id == equippedId)
                      const Positioned(right: -4, top: -4, child: _Tick()),
                  ]),
                ),
                const SizedBox(height: 4),
                Text(t.name,
                    style: _text(
                        11.5,
                        t.id == focus ? FontWeight.w800 : FontWeight.w600,
                        t.id == focus ? p.ink : p.inkSoft)),
              ]),
            ),
        ],
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Backgrounds
// ---------------------------------------------------------------------------

class _BackdropGrid extends StatelessWidget {
  final SettingsController settings;
  final WalletController wallet;
  const _BackdropGrid({required this.settings, required this.wallet});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final tile = (box.maxWidth - 40 - gap * 2) / 3;
      final preview = Size(tile - 12, (tile - 12) * 0.87);
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          mainAxisExtent: preview.height + 72,
        ),
        itemCount: CosmeticCatalog.backdrops.length,
        itemBuilder: (context, i) {
          final item = CosmeticCatalog.backdrops[i];
          final equipped = item.id == settings.backdropId;
          final owned = wallet.owns(item.id);
          return Semantics(
            button: true,
            selected: equipped,
            label: '${item.name} background',
            child: GestureDetector(
              key: ValueKey('shop-backdrop-${item.id}'),
              onTap: () {
                if (owned) {
                  settings.setBackdropId(item.id);
                } else {
                  showBuySheet(
                    context,
                    item: item,
                    wallet: wallet,
                    preview: BackdropPreview(
                        skin: item.skin, size: const Size(84, 76)),
                    onBought: () => settings.setBackdropId(item.id),
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: equipped ? AppColors.primary : p.surfaceLine,
                      width: equipped ? 2 : 1),
                ),
                child: Column(children: [
                  Stack(children: [
                    BackdropPreview(skin: item.skin, size: preview),
                    if (!owned)
                      const Positioned(
                          right: 4, top: 4, child: _LockBadge(size: 20)),
                  ]),
                  const SizedBox(height: 5),
                  Text(item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(12.5, FontWeight.w700, p.ink)),
                  const Spacer(),
                  _StatePill(
                      item: item,
                      wallet: wallet,
                      equipped: equipped,
                      small: true),
                ]),
              ),
            ),
          );
        },
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

/// Under each shop item: Equipped / Equip / its price / its ad count.
class _StatePill extends StatelessWidget {
  final CosmeticItem item;
  final WalletController wallet;
  final bool equipped;
  final bool small;

  const _StatePill({
    required this.item,
    required this.wallet,
    required this.equipped,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fs = small ? 12.0 : 13.5;
    late final Widget child;
    Color? bg;
    Color? line;
    if (equipped) {
      bg = AppColors.primary.withValues(alpha: 0.16);
      child = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_rounded, size: fs + 3, color: AppColors.primary),
        const SizedBox(width: 3),
        Text(small ? 'On' : 'Equipped',
            style: _text(fs, FontWeight.w800, AppColors.primary)),
      ]);
    } else if (wallet.owns(item.id)) {
      line = p.surfaceLine;
      child = Text('Equip', style: _text(fs, FontWeight.w800, p.ink));
    } else if (item.unlock == CosmeticUnlock.coins) {
      bg = CoinColors.gold.withValues(alpha: 0.18);
      line = CoinColors.gold.withValues(alpha: 0.6);
      child = CoinAmount(item.price,
          color: p.ink, fontSize: fs, coinSize: fs + 2);
    } else {
      bg = CoinColors.gold.withValues(alpha: 0.18);
      line = CoinColors.gold.withValues(alpha: 0.6);
      final n = '${wallet.adProgress(item.id)}/${item.price}';
      child = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.smart_display_rounded, size: fs + 3, color: p.inkSoft),
        const SizedBox(width: 3),
        Text(small ? n : '$n videos',
            style: _text(fs, FontWeight.w800, p.ink)),
      ]);
    }
    return Container(
      height: small ? 26 : 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: line == null ? null : Border.all(color: line, width: 1.3),
      ),
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
  }
}

class _LockBadge extends StatelessWidget {
  final double size;
  const _LockBadge({required this.size});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child:
            Icon(Icons.lock_rounded, size: size * 0.58, color: Colors.white),
      );
}

class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
      );
}

/// The buy sheet for a locked [item]: "Buy X?" with the price and what's left
/// after, then Buy & equip (which calls [onBought] after [wallet] spends the
/// coins). Short of coins, it says how many more and how to earn them. An
/// item saved for rewarded videos gets the watch-to-unlock sheet instead
/// (F7): progress dots, "Watch video N of K", then Equip once unlocked.
Future<void> showBuySheet(
  BuildContext context, {
  required CosmeticItem item,
  required WalletController wallet,
  required Widget preview,
  required VoidCallback onBought,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (sheet) {
      final p = sheet.palette;
      final forCoins = item.unlock == CosmeticUnlock.coins;
      if (!forCoins) {
        return _VideoUnlockSheet(
            item: item, wallet: wallet, preview: preview, onUnlocked: onBought);
      }
      final short = item.price - wallet.coins;
      final enough = forCoins && short <= 0;
      final what = item.type == CosmeticType.board
          ? 'Board, tokens, dice, snakes & ladders'
          : 'Background behind the game screens';
      Widget button(String key, String label, Color bg, Color fg,
              VoidCallback onTap) =>
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              key: ValueKey(key),
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: bg,
                foregroundColor: fg,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                    borderRadius: AppRadii.buttonRadius),
              ),
              child: Text(label, style: _text(16, FontWeight.w800, fg)),
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.surfaceLine, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Row(children: [
              preview,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(enough ? 'Buy ${item.name}?' : item.name,
                          style: _text(20, FontWeight.w900, p.ink)),
                      const SizedBox(height: 4),
                      Text(what,
                          style: _text(12.5, FontWeight.w500, p.inkSoft)),
                      const SizedBox(height: 8),
                      if (forCoins)
                        CoinAmount(item.price,
                            color: p.ink, fontSize: 17, coinSize: 21),
                    ]),
              ),
            ]),
            const SizedBox(height: 16),
            if (enough)
              Text('You\'ll have ${wallet.coins - item.price} coins left.',
                  style: _text(14, FontWeight.w600, p.inkSoft))
            else ...[
              Text('You need $short more coins',
                  style: _text(16, FontWeight.w800, p.ink)),
              const SizedBox(height: 6),
              Text(
                'Finish a match +${RewardRules.finishCoins} · win '
                '+${RewardRules.winCoins} or more\nDaily bonus up to '
                '+${RewardRules.dailyBonus(RewardRules.dailyMaxStreak)}',
                textAlign: TextAlign.center,
                style: _text(13, FontWeight.w500, p.inkSoft),
              ),
            ],
            const SizedBox(height: 16),
            if (enough) ...[
              button('buy-confirm', 'Buy & equip', CoinColors.gold,
                  CoinColors.onGold, () {
                if (wallet.buy(item.id) == BuyResult.bought) onBought();
                Navigator.of(sheet).pop();
              }),
              const SizedBox(height: 6),
              TextButton(
                key: const ValueKey('buy-cancel'),
                onPressed: () => Navigator.of(sheet).pop(),
                child:
                    Text('Not now', style: _text(15, FontWeight.w700, p.inkSoft)),
              ),
            ] else
              button('buy-ok', 'OK', p.paperDeep, p.ink,
                  () => Navigator.of(sheet).pop()),
          ]),
        ),
      );
    },
  );
}

String _what(CosmeticItem item) => item.type == CosmeticType.board
    ? 'Board, tokens, dice, snakes & ladders'
    : 'Background behind the game screens';

/// The watch-to-unlock sheet (F7) for an item saved for rewarded videos:
/// one dot per video, "Watch video N of K", and Equip once the last one
/// unlocks it. Progress is kept between visits; today's shared cap greys the
/// button out with "Come back tomorrow".
class _VideoUnlockSheet extends StatefulWidget {
  final CosmeticItem item;
  final WalletController wallet;
  final Widget preview;
  final VoidCallback onUnlocked;

  const _VideoUnlockSheet({
    required this.item,
    required this.wallet,
    required this.preview,
    required this.onUnlocked,
  });

  @override
  State<_VideoUnlockSheet> createState() => _VideoUnlockSheetState();
}

class _VideoUnlockSheetState extends State<_VideoUnlockSheet> {
  bool _busy = false;
  bool _unavailable = false;

  Future<void> _watch() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _unavailable = false;
    });
    await watchForItem(widget.wallet, widget.item.id,
        unavailable: () => _unavailable = true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = widget.item;
    return ListenableBuilder(
      listenable: widget.wallet,
      builder: (context, _) {
        final wallet = widget.wallet;
        final done = wallet.owns(item.id);
        final total = item.price;
        final watched = done ? total : wallet.adProgress(item.id);
        final cap = !done && !wallet.canWatchAd(DateTime.now());
        final line = done
            ? 'It\'s yours to keep.'
            : cap
                ? '$watched of $total watched. You\'ve used today\'s '
                    '${RewardRules.dailyAdCap} videos.'
                : watched == 0
                    ? 'Watch $total short videos to unlock it.'
                    : '$watched of $total watched. Your progress is kept.';
        Widget button;
        if (done) {
          button = _sheetButton(
            'video-unlock-equip',
            Text('Equip', style: _text(16, FontWeight.w800, Colors.white)),
            AppColors.primary,
            () {
              widget.onUnlocked();
              Navigator.of(context).pop();
            },
          );
        } else if (cap) {
          button = _sheetButton(
            'video-unlock-cap',
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.schedule_rounded, color: p.inkSoft, size: 22),
              const SizedBox(width: 7),
              Text('Come back tomorrow',
                  style: _text(16, FontWeight.w800, p.inkSoft)),
            ]),
            p.paperDeep,
            null,
          );
        } else {
          button = _sheetButton(
            'video-unlock-watch',
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.smart_display_rounded,
                  color: CoinColors.onGold, size: 22),
              const SizedBox(width: 7),
              Text('Watch video ${watched + 1} of $total',
                  style: _text(16, FontWeight.w800, CoinColors.onGold)),
            ]),
            CoinColors.gold,
            _busy ? null : _watch,
          );
        }
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: p.surfaceLine,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Row(children: [
                widget.preview,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(done ? '${item.name} unlocked!' : item.name,
                            style: _text(20, FontWeight.w900, p.ink)),
                        const SizedBox(height: 4),
                        Text(_what(item),
                            style: _text(12.5, FontWeight.w500, p.inkSoft)),
                      ]),
                ),
              ]),
              const SizedBox(height: 18),
              _VideoDots(total: total, watched: watched, done: done),
              const SizedBox(height: 10),
              Text(line,
                  key: const ValueKey('video-unlock-line'),
                  textAlign: TextAlign.center,
                  style: _text(14, FontWeight.w600, p.inkSoft)),
              if (_unavailable) ...[
                const SizedBox(height: 6),
                Text(rewardedUnavailableText,
                    key: const ValueKey('video-unlock-unavailable'),
                    textAlign: TextAlign.center,
                    style: _text(13, FontWeight.w700, p.ink)),
              ],
              const SizedBox(height: 16),
              button,
              const SizedBox(height: 6),
              TextButton(
                key: const ValueKey('video-unlock-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(done ? 'Later' : 'Not now',
                    style: _text(15, FontWeight.w700, p.inkSoft)),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _sheetButton(
          String key, Widget label, Color bg, VoidCallback? onTap) =>
      Semantics(
        button: true,
        enabled: onTap != null,
        child: Material(
          color: bg,
          borderRadius: AppRadii.buttonRadius,
          child: InkWell(
            key: ValueKey(key),
            borderRadius: AppRadii.buttonRadius,
            onTap: onTap,
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: label)),
            ),
          ),
        ),
      );
}

/// One dot per video: ticked once watched, the next one ringed.
class _VideoDots extends StatelessWidget {
  final int total;
  final int watched;
  final bool done;
  const _VideoDots(
      {required this.total, required this.watched, required this.done});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var i = 0; i < total; i++) ...[
        if (i > 0)
          Container(
            width: 34,
            height: 3,
            color: i < watched ? CoinColors.gold : p.surfaceLine,
          ),
        Container(
          key: ValueKey('video-dot-$i'),
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < watched ? CoinColors.gold : p.paperDeep,
            border: i == watched && !done
                ? Border.all(color: CoinColors.gold, width: 2)
                : null,
          ),
          child: i < watched
              ? const Icon(Icons.check_rounded,
                  size: 20, color: CoinColors.onGold)
              : Icon(Icons.smart_display_rounded, size: 18, color: p.inkSoft),
        ),
      ],
    ]);
  }
}
