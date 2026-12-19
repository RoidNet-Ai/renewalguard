import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/ui/widgets.dart';

/// A floating button drawn over a scrolling body hides whatever is beneath it,
/// and the reader cannot tell whether the text ended or was cut. The kit
/// reserves the band, and this keeps it reserved on every app that uses it.
void main() {
  testWidgets('a scrolling body ends above the floating button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {},
          icon: const Icon(Icons.add),
          label: const Text('Add'),
        ),
        body: fabSafeBody(
          ListView(
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('row $i')),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final list = tester.getRect(find.byType(ListView));
    final fab = tester.getRect(find.byType(FloatingActionButton));
    expect(list.bottom, lessThanOrEqualTo(fab.top),
        reason: 'the body runs under the floating button: '
            'list ends at ${list.bottom}, button starts at ${fab.top}');
  });
}
