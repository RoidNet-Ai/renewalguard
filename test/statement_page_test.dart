// The screen end to end: a statement is pasted, the columns are confirmed on a
// sample row, and the repeats are shown with the statement's own words under
// the cleaned name. The detection rule is covered by statement_detect_test; this
// is the part that proves the screen reads a file rather than a widget tree.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/data/store.dart';
import 'package:renewalguard/ui/statement_page.dart';

const _statement = '''Transaction Date,Post Date,Description,Category,Type,Amount,Memo
01/12/2026,01/13/2026,POS DEBIT SPOTIFY AB 1234,Shopping,Sale,-11.99,
02/12/2026,02/13/2026,POS DEBIT SPOTIFY AB 9911,Shopping,Sale,-11.99,
03/12/2026,03/13/2026,SQ *SPOTIFY AB,Shopping,Sale,-11.99,
01/20/2026,01/21/2026,NETFLIX.COM,Shopping,Sale,-15.49,
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a pasted statement is mapped, confirmed, and its repeats shown',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppController.load();
    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: const MaterialApp(home: StatementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Paste the statement text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), _statement);
    await tester.tap(find.text('That looks right'));
    await tester.pumpAndSettle();

    // The mapping step asks before it detects anything, and shows the sample.
    expect(find.text('Which column is which?'), findsOneWidget);
    expect(find.text('Date column'), findsOneWidget);
    expect(find.text('Amount column'), findsOneWidget);

    // The confirm button sits under the sample row, which a small window puts
    // off-screen; scrolling to it is what a person does too.
    await tester.scrollUntilVisible(
      find.text('That looks right'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('That looks right'));
    await tester.pumpAndSettle();

    expect(find.text('Charges that repeat'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.textContaining('On the statement:'), findsWidgets);
    expect(find.text('Netflix'), findsNothing,
        reason: 'one charge is not a repeat');
  });
}
