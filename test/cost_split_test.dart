import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/cost_split.dart';

Map<String, dynamic> e(num amount, String who, {bool settled = false}) => {
      'kind': 'expense',
      'parent': who,
      'amount': amount,
      'settled': settled,
      'date': '2026-12-04',
    };

CostSplit split(List<Map<String, dynamic>> rows) => costSplit(
      rows,
      kindField: 'kind',
      parentField: 'parent',
      amountField: 'amount',
      settledField: 'settled',
    );

void main() {
  test('no costs is even, and says it has nothing', () {
    final s = split([]);
    expect(s.balanceCents, 0);
    expect(s.even, isTrue);
    expect(s.hasAnything, isFalse);
  });

  test('one parent paid everything: the other owes half', () {
    final s = split([e(1200, 'me')]);
    expect(s.mineCents, 120000);
    expect(s.balanceCents, 60000);
    expect(s.even, isFalse);
  });

  test('both paid the same: nothing owed', () {
    final s = split([e(400, 'me'), e(400, 'other')]);
    expect(s.balanceCents, 0);
    expect(s.even, isTrue);
  });

  test('a settled cost does not move the balance, but still shows in the total',
      () {
    final s = split([e(1000, 'me', settled: true)]);
    expect(s.totalCents, 100000);
    expect(s.balanceCents, 0);
    expect(s.settledCount, 1);
    expect(s.unsettledCount, 0);
  });

  test('the odd cent stays with the payer, so the halves add up', () {
    // 10.01 paid by me: half is 5.005, which is not a coin.
    final s = split([e(10.01, 'me')]);
    expect(s.mineCents, 1001);
    expect(s.myHalfCents, 500);
    expect(s.unsettledMineCents - s.myHalfCents, 501);
    expect(s.balanceCents, 500);
  });

  test('a cent is not lost to floating point across many rows', () {
    final rows = List.generate(30, (_) => e(0.01, 'me'));
    final s = split(rows);
    expect(s.mineCents, 30);
    expect(s.balanceCents, 15);
  });

  test('a joint cost counts in the total and owes nothing', () {
    final s = split([e(500, 'shared')]);
    expect(s.totalCents, 50000);
    expect(s.jointCents, 50000);
    expect(s.balanceCents, 0);
    expect(s.unsettledCount, 1);
  });

  test('both directions cancel', () {
    final s = split([e(900, 'me'), e(300, 'other')]);
    expect(s.balanceCents, 30000); // half of 900 minus half of 300
  });

  test('the other parent can owe the other way', () {
    final s = split([e(900, 'other')]);
    expect(s.balanceCents, -45000);
    expect(s.even, isFalse);
  });

  test('a period bound drops the rows outside it', () {
    final rows = [
      {'kind': 'expense', 'parent': 'me', 'amount': 100, 'settled': false, 'date': '2026-11-30'},
      {'kind': 'expense', 'parent': 'me', 'amount': 50, 'settled': false, 'date': '2026-12-02'},
    ];
    final s = costSplit(
      rows,
      kindField: 'kind',
      parentField: 'parent',
      amountField: 'amount',
      settledField: 'settled',
      from: DateTime(2026, 12, 1),
      to: DateTime(2027, 1, 1),
      parse: DateTime.parse,
    );
    expect(s.mineCents, 5000);
  });

  test('a non-expense row and a zero amount are ignored', () {
    final s = split([
      {'kind': 'exchange', 'parent': 'me', 'amount': 100, 'settled': false},
      e(0, 'me'),
      e(20, 'me'),
    ]);
    expect(s.mineCents, 2000);
    expect(s.unsettledCount, 1);
  });
}
