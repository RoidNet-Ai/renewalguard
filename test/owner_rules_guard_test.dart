// Owner-rules guard test (Muhammad, 2026-12-15) — copy to
// test/owner_rules_guard_test.dart in every RoidNet app and keep green
// in CI. Do not weaken it to pass; fix the app instead.
// Fails on: Arabic-Indic digits in lib/ (incl. ARB), a Turkish (+90)
// number in lib/, a phone number rendered as text, an Arabic-locale
// NumberFormat (digit conversion), a wrong WhatsApp message
// (Arabic app-development text missing or English development-
// services text present — English/US contact is support email
// first, Muhammad 2026-12-18), a missing support email, RoidNet
// branding in home/onboarding/paywall files, a fat bottom bar
// (height literal >= 80 in a file with a bottom navigation bar),
// icon-only delete/edit with no text label in the same file, a
// reserved banner placeholder height, or (when ARB files exist)
// no first-entry explanation strings. Store-image freshness after
// a redesign cannot be unit-tested; it is a flutter-review visual
// checklist item — never fake a test for it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final libDir = Directory('lib');
  final files = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (f) =>
            f.path.endsWith('.dart') ||
            f.path.endsWith('.arb') ||
            f.path.endsWith('.json'),
      )
      .toList();
  String read(File f) => f.readAsStringSync();
  bool isConfig(File f) => f.path.endsWith('app_config.dart');

  test('no Arabic-Indic digits in lib (Latin 0-9 only)', () {
    for (final f in files) {
      for (final rune in read(f).runes) {
        final eastern =
            (rune >= 0x0660 && rune <= 0x0669) ||
            (rune >= 0x06F0 && rune <= 0x06F9);
        expect(
          eastern,
          isFalse,
          reason: '${f.path} contains Arabic-Indic digits; use 0-9',
        );
      }
    }
  });

  test('no Turkish number and no number rendered as text', () {
    final turkish = RegExp(r'\+90[\s\-]?5|9055\d|0090');
    final rendered = RegExp(r'Text\([^)]*(whatsappNumber|contactPhone)');
    for (final f in files) {
      final src = read(f);
      expect(
        turkish.hasMatch(src),
        isFalse,
        reason: '${f.path} contains a Turkish (+90) number',
      );
      expect(
        rendered.hasMatch(src),
        isFalse,
        reason: '${f.path} renders a phone number as text',
      );
      if (!isConfig(f)) {
        expect(
          src.contains('+963') || src.contains('963933'),
          isFalse,
          reason: '${f.path} hardcodes the WhatsApp number outside AppConfig',
        );
      }
    }
  });

  test('no Arabic-locale NumberFormat (digit conversion)', () {
    final arabicFormat = RegExp(r"NumberFormat[^;]*'ar");
    for (final f in files.where((f) => f.path.endsWith('.dart'))) {
      expect(
        arabicFormat.hasMatch(read(f)),
        isFalse,
        reason: "${f.path} formats numbers with an Arabic locale; use 'en'",
      );
    }
  });

  test('contact by market: Arabic WhatsApp, English email first', () {
    final all = files.map(read).join('\n');
    expect(
      all.contains('أرغب في الاستفسار عن خدمات تطوير التطبيقات'),
      isTrue,
      reason: 'approved Arabic WhatsApp message missing',
    );
    expect(
      all.contains('inquire about custom app development'),
      isFalse,
      reason:
          'English WhatsApp must be app support, never selling '
          'development services (2026-12-18)',
    );
    expect(
      all.contains('info@roidnet.com') || all.contains('supportEmail'),
      isTrue,
      reason:
          'support email missing; English/US UI contact is '
          'email first (2026-12-18)',
    );
    expect(
      all.contains('ملاحظات تطبيق'),
      isFalse,
      reason: 'app-notes WhatsApp message is forbidden',
    );
  });

  test('RoidNet branding stays out of home/onboarding/paywall', () {
    final banned = RegExp(r'(home|onboarding|paywall)', caseSensitive: false);
    for (final f in files.where((f) => f.path.endsWith('.dart'))) {
      if (banned.hasMatch(f.uri.pathSegments.last)) {
        expect(
          read(f).contains('RoidNet'),
          isFalse,
          reason:
              '${f.path} shows RoidNet branding; app identity '
              'first — RoidNet only in About/Settings and as the '
              'store developer name (2026-12-18)',
        );
      }
    }
  });

  test('slim bottom bar (no fat height literal)', () {
    final fat = RegExp(r'height:\s*(8\d|9\d|1\d\d)(\.0)?\b');
    for (final f in files.where((f) => f.path.endsWith('.dart'))) {
      final src = read(f);
      final hasBar =
          src.contains('NavigationBar') ||
          src.contains('BottomNavigationBar') ||
          src.contains('bottomNavigationBar');
      if (hasBar) {
        expect(
          fat.hasMatch(src),
          isFalse,
          reason:
              '${f.path} sets a fat bottom-bar height; keep it slim '
              '(~56-64dp incl. safe area)',
        );
      }
    }
  });

  test('edit/delete are clear text actions, not icon-only', () {
    // A per-file regex cannot see the widget tree. It catches an obvious
    // icon-only action, and it cannot prove that a file which passes has a label
    // on the widget that matters: it reads green on the strength of any 'delete'
    // or 'edit' anywhere in the file, including the icon's own name, which is why
    // settings_page.dart passes on Icons.delete_forever alone. Treat a pass as
    // "nothing obvious", never as proof.
    //
    // Exact identifiers, not substrings: 'Icons.edit' matched Icons.edit_note (a
    // category glyph) and 'Icons.remove_circle' matched a stepper's minus, so two
    // apps failed on pictures rather than on actions.
    final actionIcon = RegExp(
      r'Icons\.(edit|edit_outlined|delete|delete_outline|delete_forever|'
      r'remove_circle|remove_circle_outline)\b',
    );
    for (final f in files.where((f) => f.path.endsWith('.dart'))) {
      final src = read(f);
      final hasIcon = actionIcon.hasMatch(src);
      if (hasIcon) {
        final hasText =
            src.contains('Text(') &&
            (src.contains('delete') ||
                src.contains('edit') ||
                src.contains('حذف') ||
                src.contains('تعديل'));
        expect(
          hasText,
          isTrue,
          reason:
              '${f.path} has icon-only edit/delete; add clear text '
              'buttons (Edit/Delete, تعديل/حذف)',
        );
      }
    }
  });

  test('no reserved banner placeholder height', () {
    final reserved = RegExp(
      r'(banner|BannerAd|adWidget)[^;]{0,200}SizedBox\(\s*height:\s*[4-9]\d',
      dotAll: true,
    );
    for (final f in files.where((f) => f.path.endsWith('.dart'))) {
      expect(
        reserved.hasMatch(read(f)),
        isFalse,
        reason:
            '${f.path} reserves empty banner space; collapse to '
            'SizedBox.shrink() while loading/no-fill/Pro',
      );
    }
  });

  test('first-entry explanation strings exist (when ARB present)', () {
    final arb = files.where((f) => f.path.endsWith('.arb')).toList();
    if (arb.isEmpty) return;
    final all = arb.map(read).join('\n').toLowerCase();
    final explained =
        all.contains('howitworks') ||
        all.contains('how_it_works') ||
        all.contains('explain') ||
        all.contains('firsttime') ||
        all.contains('first_time') ||
        all.contains('onboarding');
    expect(
      explained,
      isTrue,
      reason:
          'no first-entry explanation/onboarding strings in ARB; '
          'non-obvious features must explain themselves on first '
          'entry with a simple example',
    );
  });

  // Apple tracking residue guard (2026-12-20): clean code is not enough —
  // a stale attached build with NSUserTrackingUsageDescription blocks App
  // Privacy Publish, so CI fails on the residue itself, and the uploaded
  // IPA is grepped the same way before upload (ios-compliance.md).
  test('no ATT, no tracking usage description in any locale', () {
    final roots = [
      Directory('lib'),
      Directory('ios'),
    ].where((d) => d.existsSync());
    final banned = [
      'NSUserTrackingUsageDescription',
      'requestTrackingAuthorization',
      'AppTrackingTransparency',
      'app_tracking_transparency',
      'nonPersonalizedAds: false',
      'nonPersonalizedAds:false',
    ];
    for (final root in roots) {
      for (final f
          in root
              .listSync(recursive: true)
              .whereType<File>()
              .where(
                (f) =>
                    f.path.endsWith('.dart') ||
                    f.path.endsWith('.swift') ||
                    f.path.endsWith('.plist') ||
                    f.path.endsWith('.strings') ||
                    f.path.endsWith('.xcprivacy'),
              )) {
        final src = f.readAsStringSync();
        for (final b in banned) {
          expect(
            src.contains(b),
            isFalse,
            reason:
                '${f.path} contains $b; no ATT/tracking by '
                'default, ads nonPersonalizedAds: true (2026-12-20)',
          );
        }
      }
    }
    final allLib = files.map(read).join('\n');
    if (allLib.contains('AdRequest(')) {
      expect(
        allLib.contains('nonPersonalizedAds: true'),
        isTrue,
        reason: 'every AdRequest must be nonPersonalizedAds: true',
      );
    }
  });

  test('PrivacyInfo: tracking false, domains empty, exactly 9 types', () {
    final manifests = Directory('ios').existsSync()
        ? Directory('ios')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('PrivacyInfo.xcprivacy'))
              .toList()
        : <File>[];
    if (manifests.isEmpty) return; // iPad checklist proves presence in IPA
    final pubspec = File('pubspec.yaml').existsSync()
        ? File('pubspec.yaml').readAsStringSync()
        : '';
    final adsPlusSubs =
        pubspec.contains('google_mobile_ads') &&
        pubspec.contains('purchases_flutter');
    for (final f in manifests) {
      final src = f.readAsStringSync();
      expect(
        RegExp(r'NSPrivacyTracking</key>\s*<false/>').hasMatch(src),
        isTrue,
        reason: '${f.path}: NSPrivacyTracking must be false',
      );
      final domains = RegExp(
        r'NSPrivacyTrackingDomains</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(src);
      if (domains != null) {
        expect(
          domains.group(1)!.contains('<string>'),
          isFalse,
          reason: '${f.path}: NSPrivacyTrackingDomains must be empty',
        );
      }
      final types = '<key>NSPrivacyCollectedDataType</key>'
          .allMatches(src)
          .length;
      if (adsPlusSubs) {
        expect(
          types,
          9,
          reason:
              '${f.path}: exactly 9 collected types for Mobile '
              'Ads + RevenueCat, all Not Linked Tracking No; '
              'found $types (3/4-type manifests blocked Publish '
              '2026-12-20)',
        );
      }
      expect(
        RegExp(r'NSPrivacyCollectedDataType(Linked|Tracking)</key>\s*<true/>')
            .hasMatch(src),
        isFalse,
        reason:
            '${f.path}: no collected type may be Linked/Tracking '
            'true; all 9 are Not Linked, Tracking No',
      );
    }
  });

  test('double-back exit on home: PopScope + AR/EN notice (2026-12-29)', () {
    final all = files.map(read).join('\n');
    expect(
      all.contains('PopScope'),
      isTrue,
      reason:
          'shell-level PopScope for double-back exit missing '
          '(Muhammad 2026-12-29, all apps, no exceptions)',
    );
    expect(
      all.contains('اضغط مرة ثانية للخروج') || all.contains('مرة ثانية للخروج'),
      isTrue,
      reason: 'Arabic double-back exit notice missing',
    );
    expect(
      all.toLowerCase().contains('again to exit'),
      isTrue,
      reason:
          'English double-back exit notice missing '
          '("Press back again to exit")',
    );
  });

  test('one shell banner above slim bar, rewarded entry, Pro unblocked', () {
    String readPath(String path) => File(path).readAsStringSync();
    final lib = files.map(read).join('\n');
    expect('const BannerAdBar()'.allMatches(lib).length, 1);
    final app = readPath('lib/app.dart');
    expect(app.contains('const BannerAdBar()'), isTrue);
    expect(app.contains('height: 64'), isTrue);
    final records = readPath('lib/ui/records_page.dart');
    expect(records.contains("s.t('rewardedOffer')"), isTrue);
    final store = readPath('lib/data/store.dart');
    expect(store.contains('!Billing.isPro.value'), isTrue);
    expect(lib.contains('freeVehicles'), isFalse);
    expect(lib.toLowerCase().contains('vehicle'), isFalse);
  });
}
