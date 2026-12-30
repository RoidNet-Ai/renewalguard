import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/reminders.dart';

/// What the app promises with a reminder, checked without a device.
///
/// A reminder that fires for a date already past, or that stacks a second copy
/// of itself every time the app is opened, is worse than no reminder: the
/// person turns notifications off and loses the ones that mattered.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  List<ReminderPlan> plan(List<Map<String, dynamic>> records) => planReminders(
    records: records,
    dueField: 'nextdue',
    now: now,
    titleOf: (r) => '${r['item']}',
    bodyOf: (r, due, daysBefore) => 'days=$daysBefore',
  );

  test(
    'a future date gets a reminder three days before and one on the day',
    () {
      final out = plan([
        {'id': 'a', 'item': 'Vaccine', 'nextdue': '2027-01-20'},
      ]);
      expect(out.length, 2);
      expect(out.first.when, DateTime(2027, 1, 17, 9));
      expect(out.last.when, DateTime(2027, 1, 20, 9));
      expect(out.first.title, 'Vaccine');
    },
  );

  test('nothing in the past is scheduled', () {
    final out = plan([
      {'id': 'b', 'item': 'Old visit', 'nextdue': '2026-01-01'},
    ]);
    expect(
      out,
      isEmpty,
      reason: 'a past date must not fire the moment it is scheduled',
    );
  });

  test('a date inside the warning window keeps only the reminder left', () {
    // Due in two days: the three-day warning is in the past, the day-of is not.
    final out = plan([
      {'id': 'c', 'item': 'Dose', 'nextdue': '2027-01-01'},
    ]);
    expect(
      out.length,
      1,
      reason:
          'the three-day warning for 2027-01-01 falls on 2026-12-29, '
          'which is already past, so only the day-of reminder is left',
    );

    final soon = plan([
      {'id': 'd', 'item': 'Dose', 'nextdue': '2026-12-31'},
    ]);
    expect(soon.length, 1);
    expect(soon.single.when, DateTime(2026, 12, 31, 9));
  });

  test('records with no due date, or no id, are skipped', () {
    final out = plan([
      {'id': 'e', 'item': 'Food', 'nextdue': ''},
      {'item': 'No id', 'nextdue': '2027-02-02'},
    ]);
    expect(out, isEmpty);
  });

  test(
    'the same record always gets the same ids, so a reschedule replaces',
    () {
      final a = plan([
        {'id': 'f', 'item': 'X', 'nextdue': '2027-03-03'},
      ]);
      final b = plan([
        {'id': 'f', 'item': 'X', 'nextdue': '2027-03-03'},
      ]);
      expect(a.map((r) => r.id).toList(), b.map((r) => r.id).toList());
      expect(
        a.first.id == a.last.id,
        isFalse,
        reason: 'the two slots must differ',
      );
    },
  );

  test(
    'the plan is sorted, so the list the app shows is the order they fire',
    () {
      final out = plan([
        {'id': 'g', 'item': 'Later', 'nextdue': '2027-06-01'},
        {'id': 'h', 'item': 'Sooner', 'nextdue': '2027-01-05'},
      ]);
      for (var i = 1; i < out.length; i++) {
        expect(out[i].when.isAfter(out[i - 1].when), isTrue);
      }
    },
  );
}
