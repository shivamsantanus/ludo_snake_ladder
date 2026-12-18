import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Reserves the top-of-screen banner area for an advertisement.
///
/// The game boards are square, so on a tall phone there's vertical slack above
/// the board; this slot claims it for a banner ad instead of leaving it empty.
///
/// For now it renders a themed placeholder ("Advertisement"). It's deliberately
/// a plain fixed-height box so a real ad view (e.g. an AdMob `AdWidget` from
/// `google_mobile_ads`) can drop straight in: give the [child] slot a loaded
/// banner and it renders that instead of the placeholder — the reserved height
/// keeps the layout from jumping when the ad loads. See the "Banner ads" chunk
/// in PROJECT_PLAN.md for wiring a real network.
class AdBannerSlot extends StatelessWidget {
  /// Reserved height for the banner. ~90 matches a large/adaptive banner and
  /// fills the top slack without crowding the board.
  final double height;

  /// A loaded ad view to show in place of the placeholder. Null → placeholder.
  final Widget? child;

  /// Room around the slot. Landscape's header strip (F6) uses a tighter one.
  final EdgeInsets padding;

  const AdBannerSlot({
    super.key,
    this.height = 90,
    this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 4),
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: padding,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: child ?? _Placeholder(palette: palette),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final AppPalette palette;

  const _Placeholder({required this.palette});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.surfaceLine),
      ),
      child: Stack(
        children: [
          // A small "AD" tag in the corner so the space reads as an ad slot
          // rather than a broken/empty card.
          Positioned(
            top: 6,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: palette.surfaceLine,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'AD',
                style: TextStyle(
                  color: palette.inkSoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              'Advertisement',
              style: TextStyle(
                color: palette.inkSoft,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
