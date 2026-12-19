import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The AdMob identifiers this app is wired to.
///
/// Real ids are injected at build time from CI secrets
/// (--dart-define=ADMOB_*), never committed. Empty or malformed ids turn
/// that format off rather than shipping a build that looks wired and earns
/// nothing. Google test ids are accepted only in proof builds
/// (ADMOB_PROOF=true), so a store build can never serve test ads.
class AdConfig {
  AdConfig._();

  static const String testPublisher = 'ca-app-pub-3940256099942544';

  /// Proof builds may serve Google's public test ads so a device can prove the
  /// ad path end to end. The flag is a compile-time constant ANDed with
  /// kReleaseMode, also a compile-time constant, so a release build cannot take
  /// this path at all: it is not "unused", it is compiled out.
  static const bool proofMode = bool.fromEnvironment('ADMOB_PROOF') && !kReleaseMode;

  /// Every banner in this engine asks for non-personalised ads, because the
  /// store listing declares no tracking and no ATT prompt. A default
  /// AdRequest() is a personalised request, so the one request object lives
  /// here and the banner builds from it: no call site can pass the flag and no
  /// rebuild can quietly drop it.
  static const AdRequest nonPersonalized =
      AdRequest(nonPersonalizedAds: true);

  /// Capture builds run with ads off: a store screenshot may not carry an ad.
  static const bool captureMode = bool.fromEnvironment('CAPTURE_MODE');

  static const String _androidAppId =
      String.fromEnvironment('ADMOB_APP_ID_ANDROID');
  static const String _iosAppId = String.fromEnvironment('ADMOB_APP_ID_IOS');
  static const String _androidBanner =
      String.fromEnvironment('ADMOB_BANNER_ANDROID');
  static const String _iosBanner = String.fromEnvironment('ADMOB_BANNER_IOS');
  static const String _androidInterstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID');
  static const String _iosInterstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_IOS');
  static const String _androidAppOpen =
      String.fromEnvironment('ADMOB_APP_OPEN_ANDROID');
  static const String _iosAppOpen =
      String.fromEnvironment('ADMOB_APP_OPEN_IOS');
  static const String _androidNative =
      String.fromEnvironment('ADMOB_NATIVE_ANDROID');
  static const String _iosNative = String.fromEnvironment('ADMOB_NATIVE_IOS');
  static const String _androidRewarded =
      String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const String _iosRewarded =
      String.fromEnvironment('ADMOB_REWARDED_IOS');

  /// Google's public test units. Used only when [proofMode] is true, which a
  /// release build can never be.
  static const String _proofBannerAndroid =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _proofBannerIos =
      'ca-app-pub-3940256099942544/2934735716';
  static const String _proofInterstitialAndroid =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _proofInterstitialIos =
      'ca-app-pub-3940256099942544/4411468910';

  /// A real id when there is one; otherwise the proof unit in a proof build;
  /// otherwise empty, which disables the placement. There is no other fallback.
  static String _unit(String real, String proof) =>
      real.isNotEmpty ? real : (proofMode ? proof : '');

  static bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;

  static String get appId => isIos ? _iosAppId : _androidAppId;
  static String get bannerUnitId => _unit(
      isIos ? _iosBanner : _androidBanner,
      isIos ? _proofBannerIos : _proofBannerAndroid);
  static String get interstitialUnitId => _unit(
      isIos ? _iosInterstitial : _androidInterstitial,
      isIos ? _proofInterstitialIos : _proofInterstitialAndroid);
  static String get appOpenUnitId => isIos ? _iosAppOpen : _androidAppOpen;
  static String get nativeUnitId => isIos ? _iosNative : _androidNative;
  static String get rewardedUnitId => isIos ? _iosRewarded : _androidRewarded;

  static final RegExp _shape = RegExp(r'^ca-app-pub-\d{16}[~/]\d+$');

  /// A usable id: right shape, and not Google's test publisher unless this
  /// is an explicit proof build.
  static bool isUsable(String id) =>
      _shape.hasMatch(id) && (proofMode || !id.startsWith(testPublisher));

  static bool get isConfigured =>
      !captureMode && isUsable(appId) && isUsable(bannerUnitId);
}

