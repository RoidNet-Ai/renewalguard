import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/core/theme.dart';
import 'package:renewalguard/data/store.dart';
import 'package:renewalguard/ui/import_page.dart';

/// The feature as the person meets it: their own exported statement, the
/// mapping step, the list of what repeats, one tap to throw something away, and
/// the subscriptions landing in the list they already had.
///
/// One test on purpose. On Flutter 3.50.3 a second widget test in the same file
/// never finishes (the same file hangs on an untouched repo), so everything
/// this file proves happens in one pass through the screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a statement becomes the subscriptions that were missing',
      (tester) async {
    // A tall phone: the whole flow on one screen, so a tap is never aimed at a
    // widget the list has not built yet.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 2400);
    addTearDown(tester.view.reset);

    final csv = File('test/corpus/chase_checking.csv').readAsStringSync();

    SharedPreferences.setMockInitialValues(<String, Object>{
      'language': 'en',
      'example_seeded': true,
      'example_active': false,
      // A subscription typed in by hand before the import existed. It has to
      // still be there afterwards.
      'records': jsonEncode(<Map<String, dynamic>>[
        {
          'id': 'hand-1',
          'service': 'Spotify',
          'amount': 12.99,
          'renews': '2026-12-20',
          'cycle': 'monthly',
          'status': 'active',
          'trial': false,
          'paid': false,
          'note': '',
        },
      ]),
    });
    final controller = await AppController.load();
    expect(controller.records.length, 1);

    Widget page(String key) => AppScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.build(controller.spec, Brightness.light, arabic: false),
            home: ImportPage(key: ValueKey<String>(key), testCsv: csv),
          ),
        );

    await tester.pumpWidget(page('first'));
    await tester.pumpAndSettle();

    // The mapping step reads a real row of the person's own file before
    // anything is detected from it.
    expect(find.text('Which column is which'), findsOneWidget);
    expect(find.text('A row from your file'), findsOneWidget);
    expect(find.text('Netflix'), findsNothing);

    await _tap(tester, find.text('Find the repeats'));

    // One row for the price rise, at both amounts.
    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Was \$9.99, now \$12.99'), findsOneWidget);

    // The yearly one was found, and the one already on the list is not offered
    // again.
    expect(find.text('Adobe Creative Cloud'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Already on your list'), findsOneWidget);

    // The barber and the supermarket are repeats, in their own section, and
    // unticked.
    expect(find.text('Repeats, but not a subscription'), findsOneWidget);
    final barberRow = find
        .ancestor(of: find.text('Kuafor Ali'), matching: find.byType(Row))
        .first;
    final barberBox = tester.widget<Checkbox>(
      find.descendant(of: barberRow, matching: find.byType(Checkbox)),
    );
    expect(barberBox.value, isFalse, reason: 'a repeat starts unticked');

    // One tap says the barber is not a subscription...
    await _tap(tester, find.descendant(of: barberRow, matching: find.byIcon(Icons.close)));
    expect(find.text('Kuafor Ali'), findsNothing);

    // ...and the next import does not bring him back.
    await tester.pumpWidget(page('second'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Find the repeats'));
    expect(find.text('Kuafor Ali'), findsNothing);
    expect(find.text('Netflix'), findsOneWidget);

    // The three subscriptions land in the list, and the hand-typed one stays.
    await _tap(tester, find.text('Add 3 subscriptions'));

    final services = controller.records.map((r) => '${r['service']}').toList();
    expect(services, contains('Netflix'));
    expect(services, contains('Adobe Creative Cloud'));
    expect(services, contains('Fitness First Istanbul'));
    expect(controller.records.any((r) => r['id'] == 'hand-1'), isTrue,
        reason: 'a record entered by hand must survive the import');

    // A subscription added from a statement knows when it charges next, which
    // is what the rest of the app reads.
    final netflix = controller.records.firstWhere((r) => r['service'] == 'Netflix');
    expect(netflix['amount'], 12.99);
    expect(netflix['renews'], '2027-01-05');
    expect(netflix['cycle'], 'monthly');
  });
}

/// Taps something, scrolling it into the list first when the list has not built
/// it yet.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.dragUntilVisible(
      finder,
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
