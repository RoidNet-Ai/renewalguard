/// The app's own metadata and the two contact routes, in one place.
///
/// Constants only: nothing here is computed from a device, and no price, id or
/// secret lives here. The WhatsApp number exists as a constant and nowhere
/// else in lib/, because a number written into a screen is a number that ends
/// up in a screenshot.
class AppConfig {
  AppConfig._();

  static const String appNameEn = 'Renewal Guard: Subscriptions';
  static const String appNameAr = 'حارس التجديد: الاشتراكات';
  static const String packageName = 'com.roidnet.renewalguard';

  static String get packageSuffix =>
      packageName.replaceFirst('com.roidnet.', '');

  /// Links carry the app's own suffix so the site can tell which app sent a
  /// visitor, without a second table of per-app URLs.
  static String get privacyPolicyUrl =>
      'https://roidnet.com/links/app-privacy.html?utm_source=$packageSuffix';
  static String get termsOfUseUrl =>
      'https://roidnet.com/links/app-terms.html?utm_source=$packageSuffix';
  static String get ourAppsUrl =>
      'https://roidnet.com/links/apps.html?utm_source=$packageSuffix';

  static const String roidnetUrl = 'https://roidnet.com/';
  static const String supportEmail = 'info@roidnet.com';
  static const String developerName = 'RoidNet';

  /// The developer's number, kept here and never rendered: the Arabic UI opens
  /// a WhatsApp chat, it does not print a phone number.
  static const String whatsappNumber = '+963933025098';

  /// Arabic UI: the development enquiry, because that is what the Arabic
  /// market is being offered.
  static String getWhatsappUrl(String languageCode) {
    final isArabic = languageCode == 'ar';
    final appName = isArabic ? appNameAr : appNameEn;
    final message = isArabic
        ? 'السلام عليكم، أنا قادم من تطبيق ($appName) وأرغب في الاستفسار عن خدمات تطوير التطبيقات المخصصة.'
        : 'Hello, I need help with the ($appName) app.';
    final digits = whatsappNumber.replaceAll('+', '').replaceAll(' ', '');
    return 'https://wa.me/$digits?text=${Uri.encodeComponent(message)}';
  }

  /// English UI: support first. A US user writes an email; WhatsApp is not the
  /// route a support conversation takes there.
  static String getSupportEmailUrl() {
    final subject = Uri.encodeComponent('$appNameEn support');
    return 'mailto:$supportEmail?subject=$subject';
  }
}
