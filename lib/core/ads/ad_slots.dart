import 'dart:async';

import 'package:clock/clock.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../billing.dart';
import 'ad_config.dart';
import 'ads_init.dart';

/// The four placements that are not the banner: interstitial, app open, native
/// and rewarded.
///
/// Every one of them is off unless all of the following hold: consent allowed
/// ads, the SDK initialised, the build is not a capture build, and the person
/// has not bought Pro. An unconfigured build asks for nothing, which is the
/// state every store screenshot and every emulator run of a release build is
/// in - a frame can never carry an ad.
///
/// Ids come from [AdConfig], which is empty until CI injects a real unit. There
/// is no invented id in this file: a missing id means the placement does not
/// run, and the run says so in the log.
class Ads {
  Ads._();

  static const String logTag = 'Ads';

  /// Ads may be shown at all: ready, not Pro, not a capture build.
  static bool get canShow =>
      AdsInit.adsReady.value && !Billing.isPro.value && !AdConfig.captureMode;

  // ---------------------------------------------------------------- interstitial

  /// A full-screen ad at a natural break, not at a tap. Shown on every
  /// [breaksBetween]th break, and never twice inside [minGap]: a person who
  /// saves three records in a minute gets one ad, not three.
  static const int breaksBetween = 3;
  static const Duration minGap = Duration(seconds: 90);

  static InterstitialAd? _interstitial;
  static bool _loadingInterstitial = false;
  static int _breaks = 0;
  static DateTime? _interstitialShownAt;

  /// Call at a break: a record saved, a report finished. Never awaited by the
  /// caller, and it never throws.
  static Future<void> atBreak() async {
    if (!canShow) return;
    _breaks++;
    if (_breaks % breaksBetween != 0) return;
    final shown = _interstitialShownAt;
    if (shown != null && clock.now().difference(shown) < minGap) return;
    final ad = _interstitial ?? await _loadInterstitial();
    if (ad == null) return;
    _interstitial = null;
    _interstitialShownAt = clock.now();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) => ad.dispose(),
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('$logTag: interstitial failed to show ${error.message}');
        ad.dispose();
      },
    );
    try {
      await ad.show();
    } catch (e) {
      debugPrint('$logTag: interstitial show threw $e');
      ad.dispose();
    }
    unawaited(_loadInterstitial());
  }

  static Future<InterstitialAd?> _loadInterstitial() async {
    if (!canShow || _loadingInterstitial) return null;
    final unit = AdConfig.interstitialUnitId;
    if (unit.isEmpty) {
      debugPrint('$logTag: no interstitial unit configured');
      return null;
    }
    _loadingInterstitial = true;
    final done = Completer<InterstitialAd?>();
    try {
      await InterstitialAd.load(
        adUnitId: unit,
        request: AdConfig.nonPersonalized,
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (!done.isCompleted) done.complete(ad);
          },
          onAdFailedToLoad: (error) {
            debugPrint('$logTag: interstitial load failed ${error.message}');
            if (!done.isCompleted) done.complete(null);
          },
        ),
      );
    } catch (e) {
      debugPrint('$logTag: interstitial load threw $e');
      if (!done.isCompleted) done.complete(null);
    } finally {
      _loadingInterstitial = false;
    }
    final ad = await done.future;
    if (ad == null) return null;
    if (!canShow) {
      ad.dispose();
      return null;
    }
    _interstitial = ad;
    return ad;
  }

  // ------------------------------------------------------------------- app open

  /// The ad shown when the app comes back from the background. Loaded once at
  /// start, shown on the next resume and never at a cold start: the first
  /// screen a person sees is their own, not an ad.
  static AppOpenAd? _appOpen;
  static bool _loadingAppOpen = false;
  static bool _seenFirstFrame = false;
  static DateTime? _appOpenLoadedAt;

  /// A loaded app-open ad older than this is stale and is reloaded.
  static const Duration appOpenLifetime = Duration(hours: 4);

  static Future<void> preloadAppOpen() async {
    _seenFirstFrame = true;
    await _loadAppOpen();
  }

  static Future<AppOpenAd?> _loadAppOpen() async {
    if (!canShow || _loadingAppOpen) return null;
    final unit = AdConfig.appOpenUnitId;
    if (unit.isEmpty) {
      debugPrint('$logTag: no app open unit configured');
      return null;
    }
    _loadingAppOpen = true;
    final done = Completer<AppOpenAd?>();
    try {
      await AppOpenAd.load(
        adUnitId: unit,
        request: AdConfig.nonPersonalized,
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            if (!done.isCompleted) done.complete(ad);
          },
          onAdFailedToLoad: (error) {
            debugPrint('$logTag: app open load failed ${error.message}');
            if (!done.isCompleted) done.complete(null);
          },
        ),
      );
    } catch (e) {
      debugPrint('$logTag: app open load threw $e');
      if (!done.isCompleted) done.complete(null);
    } finally {
      _loadingAppOpen = false;
    }
    final ad = await done.future;
    if (ad == null) return null;
    if (!canShow) {
      ad.dispose();
      return null;
    }
    _appOpen = ad;
    _appOpenLoadedAt = clock.now();
    return ad;
  }

  /// Called when the app returns to the foreground.
  static Future<void> onResume() async {
    if (!_seenFirstFrame || !canShow) return;
    var ad = _appOpen;
    final loaded = _appOpenLoadedAt;
    if (ad != null &&
        loaded != null &&
        clock.now().difference(loaded) > appOpenLifetime) {
      ad.dispose();
      ad = null;
      _appOpen = null;
    }
    ad ??= await _loadAppOpen();
    if (ad == null) return;
    _appOpen = null;
    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdDismissedFullScreenContent: (ad) => ad.dispose(),
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('$logTag: app open failed to show ${error.message}');
        ad.dispose();
      },
    );
    try {
      await ad.show();
    } catch (e) {
      debugPrint('$logTag: app open show threw $e');
      ad.dispose();
    }
    unawaited(_loadAppOpen());
  }

  // ------------------------------------------------------------------- rewarded

  /// A rewarded ad the person asked for, from the free-limit gate. True only
  /// when the reward was actually earned: a dismissed ad grants nothing.
  static Future<bool> showRewarded() async {
    if (!canShow) return false;
    final unit = AdConfig.rewardedUnitId;
    if (unit.isEmpty) {
      debugPrint('$logTag: no rewarded unit configured');
      return false;
    }
    final done = Completer<RewardedAd?>();
    try {
      await RewardedAd.load(
        adUnitId: unit,
        request: AdConfig.nonPersonalized,
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (!done.isCompleted) done.complete(ad);
          },
          onAdFailedToLoad: (error) {
            debugPrint('$logTag: rewarded load failed ${error.message}');
            if (!done.isCompleted) done.complete(null);
          },
        ),
      );
    } catch (e) {
      debugPrint('$logTag: rewarded load threw $e');
      if (!done.isCompleted) done.complete(null);
    }
    final ad = await done.future;
    if (ad == null) return false;
    if (!canShow) {
      ad.dispose();
      return false;
    }
    final earned = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!earned.isCompleted) earned.complete(false);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('$logTag: rewarded failed to show ${error.message}');
        ad.dispose();
        if (!earned.isCompleted) earned.complete(false);
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (ad, reward) {
          if (!earned.isCompleted) earned.complete(true);
        },
      );
    } catch (e) {
      debugPrint('$logTag: rewarded show threw $e');
      ad.dispose();
      if (!earned.isCompleted) earned.complete(false);
    }
    return earned.future;
  }
}

/// A native ad inside a list, labelled as an ad.
///
/// The label is drawn by this app, above the template, in the app's own type:
/// a native ad that is dressed as a record and says nothing is the one thing a
/// native placement must not do.
class NativeAdCard extends StatefulWidget {
  const NativeAdCard({super.key, this.label = 'Ad'});

  /// The word drawn above the ad: "إعلان" in Arabic, "Ad" in English.
  final String label;

  @override
  State<NativeAdCard> createState() => _NativeAdCardState();
}

class _NativeAdCardState extends State<NativeAdCard> {
  NativeAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Billing.isPro.addListener(_onChange);
    AdsInit.adsReady.addListener(_onReady);
    _onReady();
  }

  @override
  void dispose() {
    Billing.isPro.removeListener(_onChange);
    AdsInit.adsReady.removeListener(_onReady);
    _ad?.dispose();
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  void _onReady() {
    if (!mounted) return;
    if (!Ads.canShow || _ad != null) return;
    final unit = AdConfig.nativeUnitId;
    if (unit.isEmpty) return;
    final ad = NativeAd(
      adUnitId: unit,
      request: AdConfig.nonPersonalized,
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('${Ads.logTag}: native load failed ${error.message}');
          ad.dispose();
          if (!mounted) return;
          setState(() {
            _ad = null;
            _loaded = false;
          });
        },
      ),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.medium,
        cornerRadius: 16,
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded || Billing.isPro.value) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 320),
            child: AdWidget(ad: ad),
          ),
        ],
      ),
    );
  }
}
