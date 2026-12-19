import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/year_summary.dart';

/// The year figure is the reason petrecords exists, so the arithmetic is tested
/// rather than read off a render. The seed is the hard case, not the happy one:
/// a record from last year that must not count, a record with no cost that must
/// not read as zero, and two kinds that must come out as their own lines.
void main() {
  final records = <Map<String, dynamic>>[
    {'kind': 'vaccine', 'amount': 900, 'date': '2026-11-02'},
    {'kind': 'vet', 'amount': 600, 'date': '2026-12-05'},
    {'kind': 'weight', 'date': '2026-12-01'}, // no cost at all
    {'kind': 'medicine', 'amount': 450, 'date': '2025-12-05'}, // last year
  ];

  test('a year counts only its own records, and says what it left out', () {
    final y = yearSummary(records, year: 2026, dateField: 'date');
    expect(y.total, 1500);
    expect(y.counted, 2);
    expect(y.withoutCost, 1);
    expect(y.parts.map((e) => e.key).toList(), ['vaccine', 'vet']);
    expect(y.parts.first.value, 900);
  });

  test('a year with nothing in it is zero, not the other year\'s total', () {
    final y = yearSummary(records, year: 2027, dateField: 'date');
    expect(y.total, 0);
    expect(y.parts, isEmpty);
    expect(y.counted, 0);
    expect(y.withoutCost, 0);
  });

  test('parts add up to the total, and the biggest is first', () {
    final y = yearSummary(records, year: 2026, dateField: 'date');
    final sum = y.parts.fold<num>(0, (a, e) => a + e.value);
    expect(sum, y.total);
    expect(y.parts.map((e) => e.value).toList(), [900, 600]);
  });
}
