import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/renewal_plan.dart';

Map<String, dynamic> s(num amount, String cycle, String renews,
        {String status = 'active', bool trial = false}) =>
    {
      'service': 'S',
      'amount': amount,
      'cycle': cycle,
      'renews': renews,
      'status': status,
      'trial': trial,
    };

RenewalPlan plan(List<Map<String, dynamic>> rows) =>
    renewalPlan(rows, now: DateTime(2026, 12, 19), parse: DateTime.parse);

void main() {
  test('a year of mixed cycles is normalised, not added raw', () {
    final p = plan([
      s(4200, 'yearly', '2026-12-20'),
      s(240, 'monthly', '2026-12-28'),
      s(900, 'monthly', '2027-01-05'),
      s(350, 'yearly', '2027-02-01'),
    ]);
    expect(p.yearCents, (4200 + 240 * 12 + 900 * 12 + 350) * 100);
    expect(p.countedYear, 4);
  });

  test('weekly and quarterly have their own multipliers', () {
    expect(plan([s(10, 'weekly', '2027-06-01')]).yearCents, 52000);
    expect(plan([s(100, 'quarterly', '2027-06-01')]).yearCents, 40000);
  });

  test('cancelled and paused subscriptions are not a cost', () {
    final p = plan([
      s(100, 'monthly', '2026-12-20', status: 'cancelled'),
      s(100, 'monthly', '2026-12-20', status: 'paused'),
      s(100, 'monthly', '2026-12-20'),
    ]);
    expect(p.yearCents, 120000);
    expect(p.dueSoon.length, 1);
  });

  test('the window is thirty days from today, today included', () {
    // 19 December plus thirty days is 18 January, and a charge on the 18th is
    // the thirty-first day of the window, so it is not in it.
    final p = plan([
      s(10, 'monthly', '2026-12-19'),
      s(10, 'monthly', '2027-01-17'),
      s(10, 'monthly', '2027-01-18'),
    ]);
    expect(p.dueSoon.length, 2);
    expect(p.dueSoon.last.when, DateTime.utc(2027, 1, 17));
  });

  test('a trial ending in the window costs nothing now and is counted apart',
      () {
    final p = plan([s(999, 'yearly', '2026-12-25', trial: true)]);
    expect(p.dueSoon, isEmpty);
    expect(p.trialsEnding, 1);
    expect(p.dueSoonCents, 0);
  });

  test('charges due today are listed; a past date is not', () {
    final p = plan([
      s(50, 'monthly', '2026-12-18'),
      s(50, 'monthly', '2026-12-19'),
    ]);
    expect(p.dueSoon.length, 1);
    expect(p.dueSoonCents, 5000);
  });

  test('the list is in date order', () {
    final p = plan([
      s(1, 'monthly', '2027-01-02'),
      s(1, 'monthly', '2026-12-21'),
      s(1, 'monthly', '2026-12-25'),
    ]);
    expect(p.dueSoon.map((c) => c.when.day).toList(), [21, 25, 2]);
  });

  test('an empty list is not a failure', () {
    final p = plan([]);
    expect(p.hasAnything, isFalse);
    expect(p.yearCents, 0);
  });

  test('a record with no amount still counts in the yearly total as zero', () {
    final p = plan([
      {'service': 'Free', 'cycle': 'yearly', 'renews': '2026-12-20', 'status': 'active'},
    ]);
    expect(p.yearCents, 0);
    expect(p.countedYear, 1);
  });
}
