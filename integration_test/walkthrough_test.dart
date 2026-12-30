// A first-time user's walk through the app, on a device, with a picture of
// every screen it reaches.
//
// The point is not coverage: it is the question "is this app useful, and where
// does a person get stuck". So the walk goes the way a person goes - launch,
// the first-run steps, the main tabs, add one thing, open it, settings, the
// paywall, and back on every screen - and takes a screenshot at each stop.
//
// Every step tolerates what it finds: an app with no onboarding, a tab that
// does not exist in this app's nav, an editor whose fields differ. A step that
// cannot run is recorded as skipped in the log rather than failing the walk,
// because a missing screen is a finding, not a broken test.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:renewalguard/main.dart' as app;


/// Pump a fixed number of frames instead of waiting for every animation to
/// stop. A screen that shows a spinner while it waits for the store never
/// settles, and pumpAndSettle would hang the whole walk on it; a walkthrough
/// must record what is on screen, not wait for a store that is not there.
Future<void> settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final log = <String>[];

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await binding.takeScreenshot(name);
    log.add('shot $name');
  }

  Future<void> note(String line) async {
    log.add(line);
    debugPrint('WALK: $line');
  }

  testWidgets('walkthrough', (tester) async {
    await app.main();
    await settle(tester, 15);
    // Android needs the surface as an image before a screenshot can be taken.
    await binding.convertFlutterSurfaceToImage();
    await settle(tester);

    await shot(tester, '01_launch');

    // The first-run steps, if this app has them: the primary button is the
    // last FilledButton on the page and it advances until the app is done.
    for (var i = 0; i < 4; i++) {
      final next = find.byType(FilledButton);
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.last);
      await settle(tester);
      await shot(tester, '02_onboarding_${i + 1}');
    }
    await shot(tester, '03_home');

    // Every tab in this app's own nav, in order.
    final barFinder = find.byType(NavigationBar);
    if (barFinder.evaluate().isNotEmpty) {
      final bar = tester.widget<NavigationBar>(barFinder);
      final count = bar.destinations.length;
      await note('nav has $count destinations');
      for (var i = 1; i < count; i++) {
        bar.onDestinationSelected!(i);
        await settle(tester);
        await shot(tester, '04_tab_$i');
      }
      bar.onDestinationSelected!(0);
      await settle(tester);
    } else {
      await note('no bottom navigation found');
    }

    // The core action: add one thing.
    final fab = find.byType(FloatingActionButton);
    if (fab.evaluate().isNotEmpty) {
      await tester.tap(fab.first);
      await settle(tester, 8);
      await shot(tester, '05_editor');

      final fields = find.byType(TextField);
      await note('editor has ${fields.evaluate().length} text fields');
      if (fields.evaluate().isNotEmpty) {
        await tester.enterText(fields.first, 'Test entry');
        await settle(tester);
        await shot(tester, '06_editor_filled');
      }

      final save = find.text('Save');
      if (save.evaluate().isNotEmpty) {
        await tester.tap(save.last);
        await settle(tester, 8);
        await shot(tester, '07_after_save');
      } else {
        await note('no Save button on the editor');
      }
    } else {
      await note('no add button on this screen');
    }

    // Back on the main screen: the first press must warn and stay.
    await tester.binding.handlePopRoute();
    await settle(tester);
    await shot(tester, '08_first_back');

    // Settings, and the paywall from it.
    if (barFinder.evaluate().isNotEmpty) {
      final bar = tester.widget<NavigationBar>(barFinder);
      bar.onDestinationSelected!(bar.destinations.length - 1);
      await settle(tester);
      await shot(tester, '09_settings');

      final unlock = find.textContaining('Unlock');
      if (unlock.evaluate().isNotEmpty) {
        await tester.tap(unlock.first);
        await settle(tester, 8);
        await shot(tester, '10_paywall');
        final notNow = find.text('Not now');
        if (notNow.evaluate().isNotEmpty) {
          await tester.tap(notNow.last);
          await settle(tester, 8);
          await shot(tester, '11_after_paywall');
        }
      } else {
        await note('no unlock button in settings');
      }
    }

    await note('walk finished');
  });
}
