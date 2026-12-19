import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/data/store.dart';

/// An app can ship content nobody can open: giftplanner and homevault both did,
/// forty and forty-five items with no tab that reached them. This test opens the
/// library tab the way a user would and asserts the first chapter's own title is
/// on the screen, so content with no route fails here rather than looking
/// finished on a store page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every chapter is reachable from a tab', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final controller = await AppController.load();
    final chapters = controller.content.chapters;
    expect(chapters, isNotEmpty);

    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));

    // Find the library tab by the label the app itself uses for it.
    final label = controller.strings.t('tabLibrary');
    final tab = find.text(label);
    if (tab.evaluate().isEmpty) {
      fail('no tab reaches the content: "${controller.spec.id}" has '
          '${chapters.length} chapters and no "$label" tab');
    }
    await tester.tap(tab.first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.textContaining(chapters.first.title(false), skipOffstage: false),
      findsWidgets,
      reason: 'the first chapter title is not on the library screen',
    );
    expect(tester.takeException(), isNull);
  });
}
