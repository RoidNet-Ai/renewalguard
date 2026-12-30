import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'iap_config.dart';

/// The Pro state, fail-closed.
///
/// The gate is always `!isPro`: it is never conditioned on RevenueCat being
/// configured, so a missing key leaves free content open and paid content
/// locked, and a cached entitlement still unlocks a paid user who is offline.
class Billing {
  Billing._();

  static const String _cacheKey = 'pro_entitlement';

  static final ValueNotifier<bool> isPro = ValueNotifier<bool>(false);
  static bool configured = false;
  static String? lastError;

  /// What Pro lifts. Free keeps unlimited manual logging and every rate.
  static const int freeVehicles = 1;

  static bool get gating => !isPro.value;

  static Future<void> start() async {
    final prefs = await SharedPreferences.getInstance();
    isPro.value = prefs.getBool(_cacheKey) ?? false;
    configured = !kIsWeb && IapConfig.revenueCatApiKey.isNotEmpty;
    if (!configured) {
      debugPrint('Billing: unconfigured (no SDK key), gate stays closed');
      return;
    }
    try {
      await Purchases.configure(
        PurchasesConfiguration(IapConfig.revenueCatApiKey),
      );
      final info = await Purchases.getCustomerInfo();
      await _apply(info, prefs);
      debugPrint('Billing: ready pro=${isPro.value}');
    } catch (e) {
      lastError = '$e';
      debugPrint('Billing: init failed, cached pro=${isPro.value}');
    }
  }

  static Future<void> _apply(CustomerInfo info, SharedPreferences prefs) async {
    final active =
        info.entitlements.all[IapConfig.entitlementId]?.isActive ?? false;
    isPro.value = active;
    await prefs.setBool(_cacheKey, active);
  }

  /// The packages the paywall shows, in order. Empty when billing is
  /// unconfigured or the store has nothing yet; the paywall then says so
  /// instead of inventing a price.
  /// Test hook: lets a widget test render the paywall without a store.
  @visibleForTesting
  static List<Package>? debugPackages;

  static Future<List<Package>> packages() async {
    if (debugPackages != null) return debugPackages!;
    if (!configured) return const [];
    try {
      final offerings = await Purchases.getOfferings();
      final offering =
          offerings.getOffering(IapConfig.defaultOfferingId) ??
          offerings.current;
      final available = offering?.availablePackages ?? const <Package>[];
      Package? match(String id) {
        for (final p in available) {
          final storeId = p.storeProduct.identifier;
          if (storeId == id ||
              storeId.startsWith('$id:') ||
              storeId.endsWith('.$id')) {
            return p;
          }
        }
        return null;
      }

      return [
        for (final id in IapConfig.productIds)
          if (match(id) != null) match(id)!,
      ];
    } catch (e) {
      lastError = '$e';
      return const [];
    }
  }

  /// The discount packages the first close of the paywall shows. Empty when
  /// billing is unconfigured or the store has no discount offering.
  @visibleForTesting
  static List<Package>? debugDiscountPackages;

  /// A package whose store product is [id], in either of the two shapes the
  /// stores use: the bare id, or the id behind a bundle prefix.
  static bool _matches(Package p, String id) {
    final storeId = p.storeProduct.identifier;
    return storeId == id || storeId.startsWith('$id:') || storeId.endsWith('.$id');
  }

  static Future<List<Package>> discountPackages() async {
    if (debugDiscountPackages != null) return debugDiscountPackages!;
    if (!configured) return const [];
    try {
      final offerings = await Purchases.getOfferings();
      final offering = offerings.getOffering(IapConfig.discountOfferingId);
      final available = offering?.availablePackages ?? const <Package>[];
      // The welcome offering holds the discount product and nothing else, but
      // the app asks for the discount by id anyway: an offering edited in the
      // dashboard must not be able to put the base price on a sheet that says
      // "one-time offer".
      return [
        for (final p in available)
          if (_matches(p, IapConfig.lifetimeDiscount)) p,
      ];
    } catch (e) {
      lastError = '$e';
      return const [];
    }
  }

  static Future<bool> purchase(Package package) async {
    if (!configured) return false;
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      final prefs = await SharedPreferences.getInstance();
      await _apply(result.customerInfo, prefs);
      return isPro.value;
    } catch (e) {
      lastError = '$e';
      return false;
    }
  }

  static Future<bool> restore() async {
    if (!configured) return isPro.value;
    try {
      final info = await Purchases.restorePurchases();
      final prefs = await SharedPreferences.getInstance();
      await _apply(info, prefs);
      return isPro.value;
    } catch (e) {
      lastError = '$e';
      return false;
    }
  }
}
