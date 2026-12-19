import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/data/store.dart';

/// The cost screen is the reason renovationledger exists, so its arithmetic is
/// checked by code and not only by reading a render: an original scope, an
/// approved change, and two changes still pending, one of them added while the
/// other was already waiting. Every other app skips this file.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scenario = [
    {'stage': 'Strip out', 'contractor': 'A', 'kind': 'payment', 'amount': 45000, 'due': '2026-11-10', 'paid': true, 'approved': true},
    {'stage': 'Kitchen fit', 'contractor': 'A', 'kind': 'payment', 'amount': 120000, 'due': '2026-12-15', 'paid': false, 'approved': true},
    {'stage': 'Extra socket run', 'contractor': 'A', 'kind': 'change', 'amount': 6500, 'due': '2026-12-02', 'paid': false, 'approved': true},
    {'stage': 'Bathroom regrout', 'contractor': 'B', 'kind': 'change', 'amount': 3800, 'due': '2026-12-18', 'paid': false, 'approved': false},
    {'stage': 'Hall plaster repair', 'contractor': 'B', 'kind': 'change', 'amount': 1200, 'due': '2026-12-19', 'paid': false, 'approved': false},
  ];

  testWidgets('the cost screen reconciles scope, approved and pending',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'records': jsonEncode(scenario),
      'language': 'en',
    });
    final controller = await AppController.load();
    if (controller.spec.id != 'renovationledger') return;

    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));

    // Four figures, each from the same pass.
    expect(find.text(r'$165,000'), findsWidgets); // original scope
    expect(find.text(r'$6,500'), findsWidgets); // approved changes
    expect(find.text(r'$171,500'), findsWidgets); // committed
    expect(find.text(r'$5,000'), findsWidgets); // both pending changes
    expect(find.textContaining(r'$126,500'), findsWidgets); // still owed

    // The arithmetic is on the screen, including both pending changes.
    expect(
      find.textContaining(r'$165,000 original + $6,500 approved'),
      findsOneWidget,
    );
    expect(
      find.textContaining(r'$3,800 + $1,200 = $5,000 pending'),
      findsOneWidget,
    );

    // Neither pending change is lost, and neither reads as committed money.
    expect(find.text('Bathroom regrout', skipOffstage: false), findsWidgets);
    expect(find.text('Hall plaster repair', skipOffstage: false), findsWidgets);
    expect(
      find.text('Pending', skipOffstage: false),
      findsAtLeastNWidgets(2),
    );
    expect(tester.takeException(), isNull);
  });
}
