// What must NOT be called a subscription.
//
// A detector that finds eight real charges and invents three is worse than one
// that finds six and invents none: the invented ones teach the person to stop
// reading the screen. Every case here is a merchant a real statement carries
// that looks like a repeat and is not one - a weekly shop at a steady amount,
// two coffee shops whose cleaned names collide, a top-up that varies, a gym's
// annual charge with a day pass in the same month, and a subscription cancelled
// after three months (which is real, and must survive).
import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/statement/csv.dart';
import 'package:renewalguard/core/statement/detect.dart';
import 'package:renewalguard/core/statement/statement.dart';

const _header =
    'Transaction Date,Post Date,Description,Category,Type,Amount,Memo';

String _row(int year, int month, int day, String description, double amount) {
  final mm = month.toString().padLeft(2, '0');
  final dd = day.toString().padLeft(2, '0');
  final money = amount.toStringAsFixed(2);
  return '$mm/$dd/$year,$mm/$dd/$year,"$description",Shopping,Sale,$money,';
}

DetectionResult _detect(List<String> lines) {
  final table = parseCsv([_header, ...lines].join('\n'));
  final read = readStatement(table, detectFormat(table));
  expect(read.skipped, 0);
  return detectRecurring(read.rows);
}

void main() {
  test('a weekly shop at a steady amount is not a repeat without a schedule',
      () {
    final lines = <String>[];
    // Fourteen weekly visits, 51.20 to 52.40: inside the 2% band, every seven
    // days, which is a habit and not a schedule.
    final start = DateTime(2026, 1, 6);
    const baskets = [51.20, 53.40, 49.80, 55.10, 50.30, 52.75, 48.60];
    for (var i = 0; i < 26; i++) {
      final d = start.add(Duration(days: i * 7));
      lines.add(_row(d.year, d.month, d.day, 'TRADER JOES #123',
          -baskets[i % baskets.length]));
    }
    final result = _detect(lines);
    expect(result.isEmpty, isTrue,
        reason: 'a weekly shop is a habit: same amount, too often, no schedule');
  });

  test('two coffee shops whose cleaned names collide are not a charge', () {
    final lines = <String>[];
    for (var m = 1; m <= 4; m++) {
      // Both clean to "blue bottle coffee", both frequent, and a coffee with a
      // pastry costs what it costs: the amounts move well outside the band.
      lines.add(_row(2026, m, 3, 'SQ *BLUE BOTTLE COFFEE', -(4.50 + m * 0.70)));
      lines.add(_row(2026, m, 9, 'BLUE BOTTLE COFFEE 2', -(7.25 + m * 0.50)));
      lines.add(_row(2026, m, 17, 'SQ *BLUE BOTTLE COFFEE', -(5.10 + m * 0.60)));
      lines.add(_row(2026, m, 24, 'BLUE BOTTLE COFFEE 2', -(6.40 + m * 0.40)));
    }
    final result = _detect(lines);
    expect(result.isEmpty, isTrue);
  });

  test('a monthly top-up that varies by more than the band does not group', () {
    final lines = <String>[];
    final amounts = [-100.00, -104.00, -97.00, -103.00, -99.00, -105.00];
    for (var i = 0; i < amounts.length; i++) {
      lines.add(_row(2026, i + 1, 12, 'PHONE TOPUP', amounts[i]));
    }
    final result = _detect(lines);
    expect(result.monthly, isEmpty,
        reason: 'a top-up whose amount moves outside the band is not the same '
            'charge every month; it is spending');
  });

  test('a top-up inside the band on the same day does group, by the rule', () {
    // The rule is an amount within 2% on a day within three. A top-up that
    // never leaves that band is indistinguishable from a subscription here,
    // and the person's "not a charge" is what takes it off the screen.
    final lines = <String>[];
    for (var i = 0; i < 5; i++) {
      lines.add(_row(2026, i + 1, 12, 'PHONE TOPUP', -(100.00 + i * 1.5)));
    }
    final result = _detect(lines);
    expect(result.monthly.single.label, 'Phone Topup');
    expect(result.monthly.single.charges, 5);
  });

  test('a gym charging yearly is annual even with a day pass that month', () {
    final lines = [
      _row(2025, 3, 4, 'PLANET FITNESS', -24.99),
      _row(2025, 3, 18, 'PLANET FITNESS DAY PASS', -10.00),
      _row(2026, 3, 4, 'PLANET FITNESS', -24.99),
    ];
    final result = _detect(lines);
    expect(result.annual, hasLength(1));
    expect(result.annual.single.charges, 2,
        reason: 'the day pass is a different amount and a different charge');
    expect(result.monthly, isEmpty);
    expect(result.irregular, isEmpty);
  });

  test('two charges in one month at one price are not a monthly charge', () {
    final lines = <String>[
      _row(2026, 1, 5, 'NETFLIX.COM', -17.99),
      _row(2026, 1, 20, 'NETFLIX.COM', -17.99),
      _row(2026, 2, 5, 'NETFLIX.COM', -17.99),
    ];
    final result = _detect(lines);
    // The 5th and the 20th are fifteen days apart: neither is a monthly charge,
    // and the pair that is a month apart is only two charges.
    expect(result.monthly, isEmpty);
    expect(result.isEmpty, isTrue);
  });

  test('a charge cancelled after three months is still a monthly charge', () {
    final lines = [
      _row(2026, 1, 9, 'CANVA*PRO', -15.00),
      _row(2026, 2, 9, 'CANVA*PRO', -15.00),
      _row(2026, 3, 9, 'CANVA*PRO', -15.00),
    ];
    final result = _detect(lines);
    expect(result.monthly.single.label, 'Canva Pro');
    expect(result.monthly.single.charges, 3);
  });

  test('a quarterly charge is irregular, not monthly and not invented', () {
    final lines = [
      _row(2025, 8, 1, 'NORTON 360', -7.49),
      _row(2025, 11, 1, 'NORTON 360', -7.49),
      _row(2026, 2, 1, 'NORTON 360', -7.49),
    ];
    final result = _detect(lines);
    expect(result.monthly, isEmpty);
    expect(result.irregular.single.label, 'Norton');
    expect(result.onByDefault, isEmpty,
        reason: 'a repeat without a schedule is off by default');
  });
}
