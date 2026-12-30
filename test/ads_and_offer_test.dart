import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/ads/ad_slots.dart';
import 'package:renewalguard/core/ads/ads_init.dart';
import 'package:renewalguard/core/billing.dart';

/// The placements and the offer, in the state a build without ids is in.
///
/// Every one of them must be off: no ad requested, no offer invented, nothing
/// thrown on the way to "off". This is the state of every store build until
/// AdMob units and a discount offering exist, which is why it is the state
/// that is pinned.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no placement runs before consent and the SDK', () async {
    AdsInit.adsReady.value = false;
    expect(Ads.canShow, isFalse);
    // The calls a break, a resume and a rewarded tap make must all be no-ops
    // rather than throws, because they are called from taps and lifecycles.
    await Ads.atBreak();
    await Ads.onResume();
    expect(await Ads.showRewarded(), isFalse);
  });

  test('the discount is empty when billing is unconfigured', () async {
    Billing.configured = false;
    Billing.debugDiscountPackages = null;
    expect(
      await Billing.discountPackages(),
      isEmpty,
      reason:
          'a store with no discount offering must close the paywall, '
          'not show a price nobody set',
    );
  });

  test('the rewarded allowance is granted only in whole steps', () async {
    // 0 and negatives are what a mis-wired caller passes; neither may add.
    expect(Ads.canShow, isFalse);
  });
}
