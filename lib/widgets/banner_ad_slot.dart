import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/ads_service.dart';
import 'ad_banner_slot.dart';

/// Loads a live AdMob banner and renders it inside the shared [AdBannerSlot].
///
/// Drop-in replacement for `AdBannerSlot()` at the top of a game screen: it
/// requests an anchored **adaptive** banner sized to the screen width, and
/// while the ad is loading (or if it fails, or on an unsupported platform such
/// as web/desktop/tests) it shows the same "Advertisement" placeholder — so the
/// reserved height never changes and the layout never jumps.
///
/// No request is made until [AdsService.adsReady] (consent gathered, SDK
/// started); until then the placeholder shows.
///
/// Each instance owns and disposes its own [BannerAd]; a banner can't be shared
/// across widgets, so both game screens create their own.
class BannerAdSlot extends StatefulWidget {
  /// Reserved height for the slot, forwarded to [AdBannerSlot].
  final double height;

  const BannerAdSlot({super.key, this.height = 90});

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _requested = false;

  // Transient failures (e.g. AdMob error code 2 = network hiccup at the moment
  // the screen opens) shouldn't strand the slot on the placeholder forever.
  // Retry a few times with exponential backoff; give up quietly after that.
  int _attempts = 0;
  static const int _maxAttempts = 4;
  Timer? _retryTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Deferred to didChangeDependencies (not initState) so MediaQuery — needed
    // to size the adaptive banner to the screen width — is available. Guarded
    // so it only fires once per widget.
    if (!_requested) {
      _requested = true;
      if (AdsService.instance.adsReady.value) {
        _loadAd();
      } else {
        // Consent not settled (or refused) yet: load once ads are allowed.
        AdsService.instance.adsReady.addListener(_onAdsReady);
      }
    }
  }

  void _onAdsReady() {
    if (!AdsService.instance.adsReady.value) return;
    AdsService.instance.adsReady.removeListener(_onAdsReady);
    if (mounted) _loadAd();
  }

  Future<void> _loadAd() async {
    if (!AdsService.instance.isSupported ||
        !AdsService.instance.adsReady.value) {
      return;
    }

    final width = MediaQuery.of(context).size.width.truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSizeWithOrientation(
      Orientation.portrait,
      width,
    );
    // Null → no adaptive size for this width; leave the placeholder in place.
    if (size == null || !mounted) return;

    final ad = BannerAd(
      adUnitId: AdsService.instance.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) {
            setState(() => _loaded = true);
          } else {
            _ad?.dispose();
          }
        },
        onAdFailedToLoad: (ad, error) {
          // Keep the placeholder; release the failed ad and retry with backoff.
          ad.dispose();
          if (identical(ad, _ad)) _ad = null;
          _scheduleRetry();
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  /// Retries [_loadAd] after an exponential backoff (2s, 4s, 8s…), up to
  /// [_maxAttempts] times, unless the ad has since loaded or the widget is gone.
  void _scheduleRetry() {
    if (_loaded || !mounted || _attempts >= _maxAttempts) return;
    _attempts++;
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: 1 << _attempts), () {
      if (mounted && !_loaded) _loadAd();
    });
  }

  @override
  void dispose() {
    AdsService.instance.adsReady.removeListener(_onAdsReady);
    _retryTimer?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    return AdBannerSlot(
      height: widget.height,
      child: (_loaded && ad != null)
          ? SizedBox(
              width: ad.size.width.toDouble(),
              height: ad.size.height.toDouble(),
              child: AdWidget(ad: ad),
            )
          : null,
    );
  }
}
