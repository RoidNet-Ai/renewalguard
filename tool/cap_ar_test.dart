import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/data/store.dart';

/// Renders every screen to a PNG under tool/shots/, so a change can be looked
/// at instead of reasoned about. Run:
///
///   flutter test tool/cap_en_test.dart --update-goldens
///
/// One language per file on purpose: on Flutter 3.50.3 the second widget test
/// in a file hangs, so a file that renders both languages never finishes.
const String kLang = 'ar';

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
    // Icons come from the SDK, when the SDK is where this box keeps it. A
    // missing icon font draws boxes in the frame; it does not fail the render.
    'MaterialIcons': [
      if (root != null && root.isNotEmpty)
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shots $kLang', (tester) async {
    // flutter_test draws every shadow as a solid black shape, which turns an
    // elevated button into a black ring in the frame. The flag is read at
    // paint time, so it is set before the first pump and restored after.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);

    await _loadFonts();
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'language': kLang});
    final controller = await AppController.load();
    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));

    Future<void> shot(String name) async {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('shots/${kLang}_$name.png'));
    }

    await shot('00_home');
    final nav = controller.spec.nav;
    for (var i = 0; i < nav.length; i++) {
      final x = (i + 0.5) * 390 / nav.length;
      await tester.tapAt(Offset(x, 844 - 32));
      await tester.pump(const Duration(milliseconds: 400));
      await shot('${i + 1}_${nav[i]}');
    }
  });
}
