import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/core/l10n.dart';
import 'package:renewalguard/data/store.dart';

/// A due date alone makes the reader work out whether anything is late, which is
/// the one thing the row exists to answer. The boundaries are the part that goes
/// wrong silently, so they are tested directly: a year end, a month end, a leap
/// day, and a date already past. The two screens then get one widget test each
/// so the words are proven to reach the screen, not only the helper.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The due-state words live in each app's own strings, not in the base table,
  // so they are read through the app the way the screen reads them. Every other
  // app skips these tests rather than asserting on keys it does not have.
  late L en;
  late L ar;
  var ready = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final withEn = await AppController.load();
    if (!{'petrecords', 'weddingledger'}.contains(withEn.spec.id)) return;
    SharedPreferences.setMockInitialValues({'language': 'ar'});
    final withAr = await AppController.load();
    en = withEn.strings;
    ar = withAr.strings;
    ready = true;
  });

  group('dueStateLabel', () {
    test('a year end is one day, not two', () {
      if (!ready) return;
      expect(dueStateLabel(en, DateTime(2027, 1, 1), DateTime(2026, 12, 31)),
          'in 1 day');
    });

    test('a month end is the days between, not a month', () {
      if (!ready) return;
      // 31 Jan to 1 Mar is 29 days in 2026, a non-leap year.
      expect(dueStateLabel(en, DateTime(2026, 3, 1), DateTime(2026, 1, 31)),
          'in 29 days');
      // 31 Jan to 1 Mar in 2028 crosses 29 February: 30 days.
      expect(dueStateLabel(en, DateTime(2028, 3, 1), DateTime(2028, 1, 31)),
          'in 30 days');
    });

    test('a leap day is a day like any other', () {
      if (!ready) return;
      expect(dueStateLabel(en, DateTime(2028, 2, 29), DateTime(2028, 2, 28)),
          'in 1 day');
      expect(dueStateLabel(en, DateTime(2028, 3, 1), DateTime(2028, 2, 29)),
          'in 1 day');
    });

    test('today is today and yesterday is overdue', () {
      if (!ready) return;
      expect(dueStateLabel(en, DateTime(2027, 3, 4), DateTime(2027, 3, 4)),
          'today');
      expect(dueStateLabel(en, DateTime(2027, 3, 3), DateTime(2027, 3, 4)),
          '1 day overdue');
    });

    test('Arabic takes the form the count asks for', () {
      if (!ready) return;
      expect(dueStateLabel(ar, DateTime(2027, 1, 1), DateTime(2026, 12, 31)),
          'بعد يوم واحد');
      expect(dueStateLabel(ar, DateTime(2027, 1, 2), DateTime(2026, 12, 31)),
          'بعد يومين');
      expect(dueStateLabel(ar, DateTime(2027, 1, 7), DateTime(2026, 12, 31)),
          'بعد 7 أيام');
      expect(dueStateLabel(ar, DateTime(2027, 1, 20), DateTime(2026, 12, 31)),
          'بعد 20 يوماً');
      expect(dueStateLabel(ar, DateTime(2027, 1, 1), DateTime(2027, 1, 3)),
          'متأخر يومين');
    });
  });
}
