import 'package:flutter/foundation.dart';

/// What this app sells. One thing: a one-time lifetime unlock.
///
/// The app has no server and nothing recurring to pay for, and the records are the user's own, so a subscription would be rent on their
/// own data. Free limit: 8 records. The unlock removes ads and lifts the limit.
/// Closing the paywall shows the real discount product in the welcome
/// offering; closing that returns home.
///
/// The RevenueCat SDK key comes from the build (RC_ANDROID_KEY / RC_IOS_KEY,
/// the same defines the rest of the fleet uses). No key in this file: an
/// empty key leaves billing unconfigured, which fails closed.
class IapConfig {
  IapConfig._();

  static const String entitlementId = 'pro';
  static const String defaultOfferingId = 'default';

  /// The offering behind the one-time discount the paywall shows after it is
  /// closed the first time. It holds the same product at a lower price; when
  /// the store has no such offering the paywall closes instead of inventing
  /// one, because a discount that is not in the store is a lie with a price on
  /// it.
  static const String discountOfferingId = 'welcome';

  /// Fleet naming: `pro_<period>` on Google Play, and the same id behind the
  /// bundle prefix on the App Store. Billing matches either shape.
  static const String lifetime = 'pro_lifetime';
  static const String lifetimeDiscount = 'pro_lifetime_discount';
  static const List<String> productIds = [lifetime];
  static const List<String> allProductIds = [lifetime, lifetimeDiscount];

  /// Muhammad approved 2026-12-30 (USD): lifetime 7.99, real discount
  /// product 4.99. Documentation only: the paywall always shows the
  /// live store price, never these constants.
  static const String approvedLifetimeUsd = '7.99';
  static const String approvedLifetimeDiscountUsd = '4.99';

  static const String _androidDefine = String.fromEnvironment('RC_ANDROID_KEY');
  static const String _iosDefine = String.fromEnvironment('RC_IOS_KEY');

  static String get revenueCatApiKeyAndroid => _androidDefine.trim();
  static String get revenueCatApiKeyIos => _iosDefine.trim();

  static String get revenueCatApiKey =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? revenueCatApiKeyIos
      : revenueCatApiKeyAndroid;
}
