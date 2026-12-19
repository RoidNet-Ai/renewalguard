import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/guest_summary.dart';

/// Cost per guest is the reason weddingledger exists, and the case that matters
/// is the one every couple hits: a guest dropped after the deposits are paid.
/// The money does not fall when a chair does, so the per-guest figure has to
/// rise, and the screen has to say why.
void main() {
  final records = <Map<String, dynamic>>[
    {'item': 'Venue', 'category': 'venue', 'amount': 180000, 'paid': true},
    {'item': 'Catering', 'category': 'catering', 'amount': 95000, 'paid': false},
    {'item': 'Photographer', 'category': 'photos', 'amount': 45000, 'paid': false},
  ];
  const categories = {'catering', 'venue'};

  test('only catering and venue count, and paid is tracked separately', () {
    final g = guestSummary(records, guests: 120, categories: categories);
    expect(g.committed, 275000);
    expect(g.paid, 180000);
    expect(g.counted, 2);
    expect(g.perGuest, closeTo(2291.67, 0.01));
  });

  test('removing twenty guests raises the cost of each one left', () {
    final before = guestSummary(records, guests: 120, categories: categories);
    final after = guestSummary(records, guests: 100, categories: categories);
    expect(after.perGuest, closeTo(2750, 0.001));
    expect(after.perGuest, greaterThan(before.perGuest));
    // The deposits are already paid, so nothing falls back.
    expect(after.committed, before.committed);
    expect(after.paid, before.paid);
  });

  test('the whole budget gives a second, larger figure from the same count', () {
    const all = {'catering', 'venue', 'photos', 'music'};
    final venue = guestSummary(records, guests: 120, categories: categories);
    final everything = guestSummary(records, guests: 120, categories: all);
    expect(everything.committed, 320000);
    expect(everything.perGuest, closeTo(2666.67, 0.01));
    expect(everything.perGuest, greaterThan(venue.perGuest));
    // Both move the same way when the list shrinks.
    final fewer = guestSummary(records, guests: 100, categories: all);
    expect(fewer.perGuest, closeTo(3200, 0.001));
    expect(fewer.committed, everything.committed);
  });

  test('no guests is not a division by zero', () {
    final g = guestSummary(records, guests: 0, categories: categories);
    expect(g.perGuest, 0);
    expect(g.committed, 275000);
  });

  test('a record with no amount is not counted as zero money', () {
    final withEmpty = [
      ...records,
      {'item': 'Catering deposit', 'category': 'catering', 'paid': false},
    ];
    final g = guestSummary(withEmpty, guests: 100, categories: categories);
    expect(g.committed, 275000);
    expect(g.counted, 2);
  });
}
