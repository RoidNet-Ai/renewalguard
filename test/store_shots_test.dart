// Store-art captures, not regression goldens.
//
// These frames feed store/screenshots/tools/render.py. Every frame is the app's
// own widget tree drawn at phone size and written straight to PNG: no painted
// screens, nothing compared by the suite.
//
//   flutter test test/store_shots_test.dart
//
// Records are seeded through the same prefs key the app reads, so the screens
// show filled, believable entries.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/core/theme.dart';
import 'package:renewalguard/data/store.dart';
import 'package:renewalguard/ui/signature_page.dart';

/// Seven subscriptions, one of each shape the app has to handle: a monthly
/// charge, a quarterly one, a yearly one that lands today, a trial that is
/// about to convert, and one already cancelled. Seven, not eight: the app's
/// free limit is eight, and a seeded record list sitting exactly on the limit
/// puts an upsell banner on the list screen.
const _records = [
  {'service': 'Netflix', 'amount': 16, 'renews': '2026-12-24', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'Cancel in the app store.'},
  {'service': 'Spotify', 'amount': 12, 'renews': '2026-12-28', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'Family plan, five people.'},
  {'service': 'iCloud+', 'amount': 3, 'renews': '2026-12-26', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': '2 TB.'},
  {'service': 'YouTube Premium', 'amount': 14, 'renews': '2026-12-26', 'cycle': 'monthly', 'status': 'trial', 'trial': true, 'paid': false, 'note': 'Trial ends on the charge date.'},
  {'service': 'Gym', 'amount': 45, 'renews': '2027-01-05', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'Cancel 30 days ahead.'},
  {'service': 'Home insurance', 'amount': 420, 'renews': '2026-12-20', 'cycle': 'yearly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'Renews yearly, pays in one go.'},
  {'service': 'Domain', 'amount': 35, 'renews': '2027-02-01', 'cycle': 'yearly', 'status': 'active', 'trial': false, 'paid': true, 'note': 'Renews with the registrar.'},
];

/// The same list in Arabic: an Arabic screen carries Arabic service names,
/// never Latin ones.
const _recordsAr = [
  {'service': 'نتفليكس', 'amount': 16, 'renews': '2026-12-24', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'الإلغاء من متجر التطبيقات.'},
  {'service': 'سبوتيفاي', 'amount': 12, 'renews': '2026-12-28', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'خطة عائلية، خمسة أشخاص.'},
  {'service': 'آي كلاود بلس', 'amount': 3, 'renews': '2026-12-26', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'سعتان تيرابايت.'},
  {'service': 'يوتيوب بريميوم', 'amount': 14, 'renews': '2026-12-26', 'cycle': 'monthly', 'status': 'trial', 'trial': true, 'paid': false, 'note': 'تنتهي التجربة يوم الخصم.'},
  {'service': 'النادي الرياضي', 'amount': 45, 'renews': '2027-01-05', 'cycle': 'monthly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'الإلغاء قبل ثلاثين يوماً.'},
  {'service': 'تأمين المنزل', 'amount': 420, 'renews': '2026-12-20', 'cycle': 'yearly', 'status': 'active', 'trial': false, 'paid': false, 'note': 'يُجدد سنوياً دفعة واحدة.'},
  {'service': 'النطاق', 'amount': 35, 'renews': '2027-02-01', 'cycle': 'yearly', 'status': 'active', 'trial': false, 'paid': true, 'note': 'يتجدد عند المسجل.'},
];

/// Checklist progress a subscriber would have after a few weeks of use.
/// Without it every chapter reads "0 of 5 steps", which looks like an app
/// nobody opened.
const _tasks = <String, bool>{
  // The first chapter read through and closed, then a few steps further on:
  // bars at 7 of 7, 5 of 7, 3 of 7 and 2 of 6, and the rest untouched.
  'a1t1': true, 'a1t2': true, 'a2t1': true, 'a2t2': true,
  'a3t1': true, 'a3t2': true, 'a4t1': true,
  'b1t1': true, 'b1t2': true, 'b2t1': true, 'b3t1': true, 'b4t1': true,
  'c1t1': true, 'c1t2': true, 'c2t1': true,
  'e1t1': true, 'e1t2': true,
  'f1t1': true,
};

/// Where the frames go, found from wherever the test runner starts: the first
/// ancestor that holds a store/ directory. Keeps the captures out of test/.
String captureDir() {
  var d = Directory.current;
  for (var i = 0; i < 4; i++) {
    if (Directory('${d.path}/store').existsSync()) return '${d.path}/store/captures';
    d = d.parent;
  }
  return 'store/captures';
}

/// Fonts are read from disk, the way the app's own harness in tool/ does it:
/// a FontLoader waiting on a bundled asset that is not in the test bundle never
/// completes, and the run then hangs before the first frame with nothing
/// written. Icons come from the SDK cache; a missing icon font draws boxes, it
/// does not hang the run.
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final fonts = <String, List<String>>{
    'Almarai': [
      'assets/fonts/almarai/Almarai-Regular.ttf',
      'assets/fonts/almarai/Almarai-Bold.ttf',
      'assets/fonts/almarai/Almarai-ExtraBold.ttf',
    ],
    'Noto Sans': [
      'assets/fonts/noto/NotoSans-Regular.ttf',
      'assets/fonts/noto/NotoSans-Bold.ttf',
    ],
    'MaterialIcons': [
      if (root != null && root.isNotEmpty)
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    var loaded = 0;
    for (final path in entry.value) {
      final file = File(path);
      if (!file.existsSync()) continue;
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      loaded++;
    }
    if (loaded > 0) await loader.load();
  }
}

Future<AppController> _boot({required bool arabic}) async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({
    'records': jsonEncode(arabic ? _recordsAr : _records),
    'example_active': false,
    'example_seeded': true,
    'intro_seen': true,
    'tasks': jsonEncode(_tasks),
    if (arabic) 'language': 'ar',
  });
  return AppController.load();
}

Future<void> _shoot(WidgetTester tester, GlobalKey key, String name) async {
  final path = '${captureDir()}/$name.png';
  if (File(path).existsSync()) return;
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  // The test renderer draws shadows as solid shapes by default, which turns a
  // soft button shadow into a black ring. Draw the real shadow.
  debugDisableShadows = false;

  setUpAll(() async {
    Directory(captureDir()).createSync(recursive: true);
  });

  // Both languages in one test. A second test in the same file hangs: the prefs
  // instance the first test completed never resolves again, so the run sits
  // until its timeout with nothing captured for the second language.
  testWidgets('capture en and ar frames', (tester) async {
    debugDisableShadows = false; // real soft shadows, not solid shapes
    addTearDown(() => debugDisableShadows = true);
    // 390x844 logical: a real phone screen, so a capture is one screenful and
    // the frame's card is exactly that screen. 740 cut the tab bar's own labels
    // in half on this app ("Money going out" is a long tab name), and 966 left
    // blank paper above the tab bar on the sibling apps.
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _loadFonts();

    for (final arabic in [false, true]) {
      final suffix = arabic ? '_ar' : '';
      final controller = await _boot(arabic: arabic);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: RoidApp(controller: controller)));
      await tester.pump(const Duration(milliseconds: 600));

      final nav = controller.spec.nav.isEmpty
          ? const ['signature', 'records', 'tools', 'library', 'settings']
          : controller.spec.nav;
      for (var i = 0; i < nav.length; i++) {
        if (i > 0) {
          await tester.tap(find.byType(NavigationDestination).at(i));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
        }
        await _shoot(tester, key, 'tab_${nav[i]}$suffix');
      }

      // The home page on its own, so the frame carries no navigation bar.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final homeKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: homeKey,
          child: AppScope(
            controller: controller,
            child: Builder(
              builder: (context) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.build(controller.spec, Brightness.light, arabic: arabic),
                locale: arabic ? const Locale('ar') : const Locale('en'),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: const SignaturePage(),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await _shoot(tester, homeKey, 'home$suffix');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
    // _shoot runs inside runAsync, which lets real platform messages through: a
    // system-font notification can land after the last capture and schedule a
    // frame callback. Pump once more so it runs here, while the binding is still
    // up, instead of being reported as an animation left running after the tree
    // was disposed. Let any message already in flight arrive, then pump it.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }, timeout: const Timeout(Duration(seconds: 45)));
}
