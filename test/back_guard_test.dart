import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/core/l10n.dart';
import 'package:renewalguard/data/store.dart';

/// Android's back button, held to the rule the app promises.
///
/// Two kinds of check live here, and both are load-bearing:
///
/// * The behaviour: a first press warns and stays, a second press inside two
///   seconds leaves, a press on any other tab goes to the first tab, and a
///   press minutes later is a first press again.
/// * The source: the guard file exists, it is the thing app.dart builds, and it
///   still carries the exit call and the two-second window. Deleting the
///   behaviour turns this red before a build can ship without it, which is the
///   protection the task asks for - a rule enforced by a file the work can
///   delete is a suggestion.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const exitMethod = 'SystemNavigator.pop';

  /// The app's own platform channel, watched for the exit call. Everything else
  /// the app sends there during a pump is answered with null, as the shell
  /// would answer it.
  List<MethodCall> watchPlatform(WidgetTester tester) {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return calls;
  }

  int exits(List<MethodCall> calls) =>
      calls.where((c) => c.method == exitMethod).length;

  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'intro_seen': true});
    final controller = await AppController.load();
    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// The system back button, delivered the way Android delivers it.
  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  final hint = baseStrings['en']!['backExitHint']!;

  testWidgets('the first press warns and the app stays', (tester) async {
    final calls = watchPlatform(tester);
    await pumpApp(tester);

    await pressBack(tester);

    expect(
      find.text(hint),
      findsOneWidget,
      reason: 'a first press must say «press back again», in words',
    );
    expect(exits(calls), 0, reason: 'a first press must not leave the app');
    expect(find.byType(Scaffold), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the second press inside two seconds leaves', (tester) async {
    final calls = watchPlatform(tester);
    await pumpApp(tester);

    await pressBack(tester);
    await pressBack(tester);

    expect(exits(calls), 1, reason: 'the second press must leave the app');
  });

  testWidgets('a press after the window is a first press again', (
    tester,
  ) async {
    final calls = watchPlatform(tester);
    var now = DateTime(2026, 12, 30, 12);
    await withClock(Clock(() => now), () async {
      await pumpApp(tester);

      await pressBack(tester);
      expect(exits(calls), 0);

      // Three seconds later: the window has closed, so this press warns again.
      now = now.add(const Duration(seconds: 3));
      await pressBack(tester);
      expect(
        exits(calls),
        0,
        reason: 'a press minutes later must not close a running app',
      );

      // One second after that warning: the second press, and it leaves.
      now = now.add(const Duration(seconds: 1));
      await pressBack(tester);
      expect(exits(calls), 1);
    });
  });

  testWidgets('back on another tab returns to the first tab', (tester) async {
    final calls = watchPlatform(tester);
    await pumpApp(tester);

    // By the bar's own callback, not by a label: every app in the fleet names
    // its tabs differently, and a test that taps "Settings" is a test of one
    // app's words rather than of the rule.
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    bar.onDestinationSelected!(bar.destinations.length - 1);
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      isNot(0),
      reason: 'the test must first be on another tab',
    );

    await pressBack(tester);

    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
      reason: 'back on another tab goes to the first tab, not out',
    );
    expect(exits(calls), 0);
  });

  test('the guard cannot be deleted without a red', () {
    final guardFile = File('lib/core/back_guard.dart');
    expect(
      guardFile.existsSync(),
      isTrue,
      reason: 'the back guard has its own file; removing it must fail here',
    );

    final guard = guardFile.readAsStringSync();
    final app = File('lib/app.dart').readAsStringSync();

    expect(
      guard.contains('PopScope('),
      isTrue,
      reason: 'the guard must intercept the system back press',
    );
    expect(
      guard.contains('canPop: false'),
      isTrue,
      reason: 'the system must never pop the route behind the guard',
    );
    expect(
      guard.contains('SystemNavigator.pop()'),
      isTrue,
      reason: 'the second press is what leaves the app',
    );
    expect(
      guard.contains('Duration(seconds: 2)'),
      isTrue,
      reason: 'the second press counts inside two seconds',
    );

    expect(
      app.contains('BackGuard('),
      isTrue,
      reason: 'app.dart must build the guard, not just define it',
    );
    expect(
      app.contains("t('backExitHint')"),
      isTrue,
      reason: 'the warning comes from the string table, in both languages',
    );

    for (final code in ['en', 'ar']) {
      expect(
        baseStrings[code]!.containsKey('backExitHint'),
        isTrue,
        reason: 'the warning is missing in $code',
      );
    }
    expect(baseStrings['ar']!['backExitHint'], contains('مرة ثانية'));
  });
}
