import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob ids pinned from the live AdMob records for renewalguard (Android and iOS,
/// five units each), fetched by CI by exact name and platform.
/// Dart-defines may override; release never uses a test id.
class AdConfig {
  AdConfig._();
  static const String testPublisher = 'ca-app-pub-3940256099942544';
  static const bool proofMode = bool.fromEnvironment('ADMOB_PROOF') && !kReleaseMode;
  static const AdRequest nonPersonalized = AdRequest(nonPersonalizedAds: true);
  static const bool captureMode = bool.fromEnvironment('CAPTURE_MODE') && !kReleaseMode;
  static const String _pinnedAppAndroid = 'ca-app-pub-1953373847953177~9784639918';
  static const String _pinnedAppIos = 'ca-app-pub-1953373847953177~2728276970';
  static const String _pinnedBannerAndroid = 'ca-app-pub-1953373847953177/7158476576';
  static const String _pinnedBannerIos = 'ca-app-pub-1953373847953177/9593068228';
  static const String _pinnedInterAndroid = 'ca-app-pub-1953373847953177/5845394909';
  static const String _pinnedInterIos = 'ca-app-pub-1953373847953177/8614340118';
  static const String _pinnedOpenAndroid = 'ca-app-pub-1953373847953177/7742386771';
  static const String _pinnedOpenIos = 'ca-app-pub-1953373847953177/9102113636';
  static const String _pinnedNativeAndroid = 'ca-app-pub-1953373847953177/5601852325';
  static const String _pinnedNativeIos = 'ca-app-pub-1953373847953177/9839791874';
  static const String _pinnedRewardedAndroid = 'ca-app-pub-1953373847953177/4532313231';
  static const String _pinnedRewardedIos = 'ca-app-pub-1953373847953177/8036443972';
  static const String _envAppAndroid = String.fromEnvironment('ADMOB_renewalguard_ID_ANDROID');
  static const String _envAppIos = String.fromEnvironment('ADMOB_renewalguard_ID_IOS');
  static const String _envBannerAndroid = String.fromEnvironment('ADMOB_BANNER_ANDROID');
  static const String _envBannerIos = String.fromEnvironment('ADMOB_BANNER_IOS');
  static const String _envInterAndroid = String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID');
  static const String _envInterIos = String.fromEnvironment('ADMOB_INTERSTITIAL_IOS');
  static const String _envOpenAndroid = String.fromEnvironment('ADMOB_renewalguard_OPEN_ANDROID');
  static const String _envOpenIos = String.fromEnvironment('ADMOB_renewalguard_OPEN_IOS');
  static const String _envNativeAndroid = String.fromEnvironment('ADMOB_NATIVE_ANDROID');
  static const String _envNativeIos = String.fromEnvironment('ADMOB_NATIVE_IOS');
  static const String _envRewardedAndroid = String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const String _envRewardedIos = String.fromEnvironment('ADMOB_REWARDED_IOS');
  static bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;
  static String _real(String env,String pinned,String proof) =>
      proofMode ? proof : (env.isNotEmpty ? env : pinned);
  static String get appId => isIos
      ? _real(_envAppIos,_pinnedAppIos,'ca-app-pub-3940256099942544~1458002511')
      : _real(_envAppAndroid,_pinnedAppAndroid,'ca-app-pub-3940256099942544~3347511713');
  static String get bannerUnitId => isIos
      ? _real(_envBannerIos,_pinnedBannerIos,'ca-app-pub-3940256099942544/2934735716')
      : _real(_envBannerAndroid,_pinnedBannerAndroid,'ca-app-pub-3940256099942544/6300978111');
  static String get interstitialUnitId => isIos
      ? _real(_envInterIos,_pinnedInterIos,'ca-app-pub-3940256099942544/4411468910')
      : _real(_envInterAndroid,_pinnedInterAndroid,'ca-app-pub-3940256099942544/1033173712');
  static String get appOpenUnitId => isIos
      ? _real(_envOpenIos,_pinnedOpenIos,'ca-app-pub-3940256099942544/5575463023')
      : _real(_envOpenAndroid,_pinnedOpenAndroid,'ca-app-pub-3940256099942544/9257395921');
  static String get nativeUnitId => isIos
      ? _real(_envNativeIos,_pinnedNativeIos,'ca-app-pub-3940256099942544/3986624511')
      : _real(_envNativeAndroid,_pinnedNativeAndroid,'ca-app-pub-3940256099942544/2247696110');
  static String get rewardedUnitId => isIos
      ? _real(_envRewardedIos,_pinnedRewardedIos,'ca-app-pub-3940256099942544/1712485313')
      : _real(_envRewardedAndroid,_pinnedRewardedAndroid,'ca-app-pub-3940256099942544/5224354917');
  static final RegExp _shape = RegExp(r'^ca-app-pub-\d{16}[~/]\d+$');
  static bool isUsable(String id) =>
      _shape.hasMatch(id) && (proofMode || !id.startsWith(testPublisher));
  static bool get isConfigured => !captureMode &&
      isUsable(appId) && isUsable(bannerUnitId) &&
      isUsable(interstitialUnitId) && isUsable(appOpenUnitId) &&
      isUsable(nativeUnitId) && isUsable(rewardedUnitId);
}
