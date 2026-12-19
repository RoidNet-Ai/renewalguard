import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/data/store.dart';

/// A screen that throws or overflows on a small phone is broken for everyone
/// who owns one, and the person testing it never sees it because they hold a
/// large phone. This walks every tab in both languages at the two narrowest
/// widths that still ship, at a raised text scale, and fails on the first
/// exception any screen raises.
///
/// The reason names the tab being tapped, not the page at fault: the shell is
/// an IndexedStack, which builds every page at once, so a fault on the library
/// page surfaces while the records tab is being opened. Read the widget named
/// in the failure, not the tab in the reason.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every tab draws at 320 and 360 dp in both languages',
      (tester) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;

    for (final size in const [Size(320, 640), Size(360, 740)]) {
      for (final language in const ['en', 'ar']) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;

        SharedPreferences.setMockInitialValues({'language': language});
        final controller = await AppController.load();
        await tester.pumpWidget(RoidApp(controller: controller));
        await tester.pump(const Duration(milliseconds: 300));

        var where = '$language ${size.width.toInt()} opening screen';
        expect(tester.takeException(), isNull, reason: where);

        final nav = controller.spec.nav;
        for (var i = 0; i < nav.length; i++) {
          final x = (i + 0.5) * size.width / nav.length;
          await tester.tapAt(Offset(x, size.height - 30));
          await tester.pump(const Duration(milliseconds: 300));
          where = '$language ${size.width.toInt()} tab ${nav[i]}';
          expect(tester.takeException(), isNull, reason: where);
        }
      }
    }
  });
}
