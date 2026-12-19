import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/binder_gaps.dart';

const areas = ['identity', 'insurance', 'money', 'property', 'medical', 'contacts', 'digital'];

BinderGaps gaps(List<Map<String, dynamic>> rows, {DateTime? now}) => binderGaps(
      rows,
      areas: areas,
      now: now ?? DateTime(2026, 12, 19),
      parse: DateTime.parse,
    );

void main() {
  test('an empty binder names every area as missing', () {
    final g = gaps([]);
    expect(g.missingAreas, areas);
    expect(g.total, 0);
    expect(g.anythingWrong, isTrue);
  });

  test('a complete, confirmed, in-date binder has nothing wrong', () {
    final rows = [
      for (final a in areas)
        {'area': a, 'done': true, 'reviewed': '2027-01-01'},
    ];
    final g = gaps(rows);
    expect(g.missingAreas, isEmpty);
    expect(g.unconfirmed, 0);
    expect(g.overdue, 0);
    expect(g.anythingWrong, isFalse);
  });

  test('one area with nothing in it is named, the rest are not', () {
    final g = gaps([
      for (final a in areas.where((a) => a != 'medical'))
        {'area': a, 'done': true, 'reviewed': '2027-01-01'},
    ]);
    expect(g.missingAreas, ['medical']);
  });

  test('a review dated yesterday is overdue; one dated today is not', () {
    final g = gaps([
      {'area': 'identity', 'done': true, 'reviewed': '2026-12-18'},
      {'area': 'insurance', 'done': true, 'reviewed': '2026-12-19'},
    ]);
    expect(g.overdue, 1);
    expect(g.worstOverdue, DateTime.utc(2026, 12, 18));
  });

  test('the oldest overdue date is the one reported', () {
    final g = gaps([
      {'area': 'identity', 'done': true, 'reviewed': '2025-06-01'},
      {'area': 'money', 'done': true, 'reviewed': '2024-09-14'},
      {'area': 'property', 'done': true, 'reviewed': '2026-11-30'},
    ]);
    expect(g.overdue, 3);
    expect(g.worstOverdue, DateTime.utc(2024, 9, 14));
  });

  test('a record with no review date is not counted as overdue', () {
    final g = gaps([{'area': 'identity', 'done': false}]);
    expect(g.overdue, 0);
    expect(g.unconfirmed, 1);
    expect(g.worstOverdue, isNull);
  });

  test('an area present but unconfirmed still counts as recorded', () {
    final g = gaps([{'area': 'medical', 'done': false, 'reviewed': '2027-01-01'}]);
    expect(g.missingAreas, isNot(contains('medical')));
    expect(g.unconfirmed, 1);
  });

  test('a review due on the last day of the year is not overdue that morning', () {
    final g = gaps(
      [{'area': 'identity', 'done': true, 'reviewed': '2026-12-31'}],
      now: DateTime(2026, 12, 31, 9),
    );
    expect(g.overdue, 0);
  });

  test('a record in an area the spec does not list is still counted', () {
    final g = gaps([{'area': 'pets', 'done': true, 'reviewed': '2027-01-01'}]);
    expect(g.total, 1);
    expect(g.missingAreas.length, areas.length);
  });
}
