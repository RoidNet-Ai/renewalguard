// The detection rule, and the four cases that are easy to get wrong: a credit
// that happens to equal a subscription, two merchants whose cleaned names
// collide, a monthly charge that skips a month, and a price rise that must stay
// one charge instead of becoming two.
import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/statement/csv.dart';
import 'package:renewalguard/core/statement/detect.dart';
import 'package:renewalguard/core/statement/statement.dart';

const _header =
    'Transaction Date,Post Date,Description,Category,Type,Amount,Memo';

String _row(int year, int month, int day, String description, double amount) {
  final mm = month.toString().padLeft(2, '0');
  final dd = day.toString().padLeft(2, '0');
  final date = '$mm/$dd/$year';
  final money = amount.toStringAsFixed(2);
  return '$date,$date,"$description",Shopping,Sale,$money,';
}

DetectionResult _detect(
  List<String> lines, {
  Set<String> dismissed = const {},
  Set<String> confirmedRenewals = const {},
}) {
  final table = parseCsv([_header, ...lines].join('\n'));
  final format = detectFormat(table);
  final read = readStatement(table, format);
  expect(read.skipped, 0, reason: 'the fixture has to be readable first');
  return detectRecurring(
    read.rows,
    dismissed: dismissed,
    confirmedRenewals: confirmedRenewals,
  );
}

/// Eighteen months of a Chase card export: the window that lets a price rise
/// and an annual charge both happen inside one file.
List<String> _eighteenMonths() {
  final lines = <String>[];
  for (var i = 0; i < 18; i++) {
    final year = 2025 + (i ~/ 12);
    final month = i % 12 + 1;
    // Monthly, one charge 1.75% higher: inside the 2% band, so one charge.
    lines.add(_row(year, month, 12, 'POS DEBIT SPOTIFY AB 1234',
        i == 7 ? -12.20 : -11.99));
    // Monthly, one charge 1.94% higher: still inside the band.
    lines.add(_row(year, month, 20, 'NETFLIX.COM', i == 10 ? -15.79 : -15.49));
    // Two memberships that clean to one name, on the same day, interleaved.
    lines.add(_row(year, month, 5, 'PLANET FITNESS', -24.99));
    lines.add(_row(year, month, 5, 'PLANET FITNESS LLC', -39.99));
    // One charge that changed price once, from July 2025.
    lines.add(_row(year, month, 3, 'DISNEY PLUS', i < 6 ? -7.99 : -10.99));
    // Monthly, with May 2025 never billed.
    if (i != 4) lines.add(_row(year, month, 8, 'AUDIBLE', -14.95));
  }
  // Annual: the same merchant, twelve months apart.
  lines.add(_row(2025, 3, 15, 'AMAZON PRIME*2X9K1', -139.00));
  lines.add(_row(2026, 3, 15, 'AMAZON PRIME*2X9K1', -139.00));
  // Irregular: the same amount three times with no month in common. A repeat
  // whose amounts move is spending, not a charge, and is not shown at all.
  lines.add(_row(2025, 2, 10, 'AIRBNB', -320.00));
  lines.add(_row(2025, 5, 20, 'AIRBNB', -320.00));
  lines.add(_row(2025, 9, 1, 'AIRBNB', -320.00));
  // One-off purchases: no series at all.
  lines.add(_row(2025, 3, 4, 'AMAZON MKTPL*2K4LM9', -24.50));
  lines.add(_row(2025, 4, 19, 'AMAZON MKTPL*2X1QQ2', -9.99));
  lines.add(_row(2025, 6, 2, 'AMAZON MKTPL*9Z8YY1', -6.99));
  // A refund of a subscription's amount, arriving as money in.
  lines.add(_row(2025, 7, 15, 'SPOTIFY AB', 11.99));
  return lines;
}

void main() {
  group('eighteen months of one statement', () {
    late DetectionResult result;
    setUpAll(() => result = _detect(_eighteenMonths()));

    test('six monthly charges, one annual, one irregular', () {
      expect(result.monthly, hasLength(6));
      expect(result.monthly.map((s) => s.label).toSet(), {
        'Planet Fitness',
        'Spotify',
        'Disney Plus',
        'Audible',
        'Netflix',
      });
      expect(result.annual, hasLength(1));
      expect(result.annual.single.label, 'Amazon Prime');
      expect(result.irregular, hasLength(1));
      expect(result.irregular.single.label, 'Airbnb');
    });

    test('a monthly charge is eighteen charges from eighteen months', () {
      final spotify = result.monthly.firstWhere((s) => s.label == 'Spotify');
      expect(spotify.charges, 18);
      expect(spotify.amount, 11.99);
      expect(spotify.priceChanged, isFalse,
          reason: 'a charge 1.75% higher is inside the 2% band, not a rise');
      expect(spotify.kind, SeriesKind.monthly);
      expect(spotify.nextExpected, DateTime(2026, 7, 12));
    });

    test('the credit that equals a subscription does not extend it', () {
      final spotify = result.monthly.firstWhere((s) => s.label == 'Spotify');
      expect(spotify.charges, 18,
          reason: 'the 11.99 refund in July 2025 is money in, not a charge');
      expect(spotify.dates.any((d) => d == DateTime(2025, 7, 15)), isFalse);
    });

    test('a price rise is one charge with a price history, not two', () {
      final disney = result.monthly.firstWhere((s) => s.label == 'Disney Plus');
      expect(disney.charges, 18);
      expect(disney.prices, hasLength(2));
      expect(disney.prices[0].amount, 7.99);
      expect(disney.prices[1].amount, 10.99);
      expect(disney.prices[0].charges, 6);
      expect(disney.prices[1].charges, 12);
      expect(disney.amount, 10.99);
    });

    test('two merchants that clean to one name stay two when they interleave',
        () {
      final fitness =
          result.monthly.where((s) => s.label == 'Planet Fitness').toList();
      expect(fitness, hasLength(2));
      expect(fitness.map((s) => s.amount).toSet(), {24.99, 39.99});
      // The raw line is carried so a wrong grouping is visible and correctable.
      expect(fitness.map((s) => s.rawMerchant).toSet(),
          {'PLANET FITNESS', 'PLANET FITNESS LLC'});
      expect(fitness[0].id, isNot(fitness[1].id));
    });

    test('a monthly charge that skips a month is still monthly', () {
      final audible = result.monthly.firstWhere((s) => s.label == 'Audible');
      expect(audible.charges, 17);
      expect(audible.kind, SeriesKind.monthly);
    });

    test('an annual charge is two charges twelve months apart', () {
      final prime = result.annual.single;
      expect(prime.charges, 2);
      expect(prime.amount, 139.00);
      expect(prime.nextExpected, DateTime(2027, 3, 15));
    });

    test('irregular repeats are shown separately and off by default', () {
      expect(result.irregular.single.kind, SeriesKind.irregular);
      expect(result.irregular.single.nextExpected, isNull);
      expect(result.onByDefault.map((s) => s.label), isNot(contains('Airbnb')));
      expect(result.count, 8);
      expect(result.onByDefault, hasLength(7));
    });

    test('a dismissal survives a later price rise', () {
      // Dismissed at 7.99; the next import carries the same charge at 10.99.
      final before = _detect([
        _row(2025, 1, 3, 'DISNEY PLUS', -7.99),
        _row(2025, 2, 3, 'DISNEY PLUS', -7.99),
        _row(2025, 3, 3, 'DISNEY PLUS', -7.99),
      ]);
      final id = before.monthly.single.id;
      final after = _detect([
        _row(2025, 1, 3, 'DISNEY PLUS', -7.99),
        _row(2025, 2, 3, 'DISNEY PLUS', -7.99),
        _row(2025, 3, 3, 'DISNEY PLUS', -7.99),
        _row(2025, 4, 3, 'DISNEY PLUS', -10.99),
        _row(2025, 5, 3, 'DISNEY PLUS', -10.99),
      ], dismissed: {id});
      expect(after.monthly, isEmpty,
          reason: 'the identity is the amount it first charged, so the rise '
              'does not bring the dismissed charge back');
    });

    test('a dismissal survives the next import of the same statement', () {
      final spotify = result.monthly.firstWhere((s) => s.label == 'Spotify');
      final again = _detect(_eighteenMonths(), dismissed: {spotify.id});
      expect(again.monthly.map((s) => s.label), isNot(contains('Spotify')));
      expect(again.monthly, hasLength(5));
      // The identity does not move with the price, so a rise cannot resurrect it.
      expect(spotify.id, contains('11.99'));
    });
  });

  test('a charge 3% away is not the same charge', () {
    final result = _detect([
      _row(2026, 1, 1, 'SERVICE CO', -10.00),
      _row(2026, 2, 1, 'SERVICE CO', -10.00),
      _row(2026, 3, 1, 'SERVICE CO', -10.30),
      _row(2026, 4, 1, 'SERVICE CO', -10.00),
    ]);
    final series = result.monthly.single;
    expect(series.amount, 10.00);
    expect(series.charges, 3,
        reason: 'the 10.30 is outside the 2% band and is not part of the charge');
  });

  test('a charge seven days off the day is a different charge', () {
    final result = _detect([
      _row(2026, 1, 1, 'SERVICE CO', -10.00),
      _row(2026, 2, 1, 'SERVICE CO', -10.00),
      _row(2026, 3, 8, 'SERVICE CO', -10.00),
    ]);
    // The 8 March charge is a week off the day and starts nothing; the two that
    // agree are a repeat without enough charges to be a monthly one.
    expect(result.monthly, isEmpty);
  });

  test('two charges are not enough for a monthly charge', () {
    final result = _detect([
      _row(2026, 1, 1, 'SERVICE CO', -10.00),
      _row(2026, 2, 1, 'SERVICE CO', -10.00),
    ]);
    expect(result.isEmpty, isTrue);
  });

  test('a renewal that changed price is a question, not a finding', () {
    final result = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -139.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -149.00),
    ]);
    expect(result.annual, isEmpty,
        reason: 'joining them would also join two unrelated charges a year '
            'apart, so it asks instead of guessing');
    expect(result.asked, hasLength(1));
    expect(result.asked.single.firstAmount, 139.00);
    expect(result.asked.single.secondAmount, 149.00);
    expect(result.asked.single.firstDate, DateTime(2025, 6, 1));
    expect(result.asked.single.secondDate, DateTime(2026, 6, 1));
  });

  test('answering yes makes it one annual charge with two prices', () {
    final first = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -139.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -149.00),
    ]);
    final yes = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -139.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -149.00),
    ], confirmedRenewals: {first.asked.single.id});
    expect(yes.asked, isEmpty);
    expect(yes.annual, hasLength(1));
    expect(yes.annual.single.charges, 2);
    expect(yes.annual.single.prices.first.amount, 139.00);
    expect(yes.annual.single.prices.last.amount, 149.00);
  });

  test('answering no takes the question away', () {
    final first = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -139.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -149.00),
    ]);
    final no = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -139.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -149.00),
    ], dismissed: {first.asked.single.id});
    expect(no.asked, isEmpty);
    expect(no.annual, isEmpty);
    expect(no.isEmpty, isTrue);
  });

  test('a monthly shop at a different amount is not asked about', () {
    final lines = <String>[];
    for (var i = 0; i < 14; i++) {
      final year = 2025 + (i ~/ 12);
      final month = i % 12 + 1;
      lines.add(_row(year, month, 4, 'WHOLEFDS MKT 10234', -(60 + i * 7).toDouble()));
    }
    final result = _detect(lines);
    expect(result.asked, isEmpty,
        reason: 'a grocery bill is not a renewal that changed price');
  });

  test('two charges twelve months apart are annual', () {
    final result = _detect([
      _row(2025, 6, 1, 'DOMAIN RENEWAL', -12.00),
      _row(2026, 6, 1, 'DOMAIN RENEWAL', -12.00),
    ]);
    expect(result.annual.single.amount, 12.00);
    expect(result.monthly, isEmpty);
  });

  test('a merchant the statement names differently each month still groups', () {
    final result = _detect([
      _row(2026, 1, 4, 'POS DEBIT SPOTIFY AB 1234 XX', -11.99),
      _row(2026, 2, 4, 'POS DEBIT SPOTIFY AB 9911 XX', -11.99),
      _row(2026, 3, 4, 'SQ *SPOTIFY AB', -11.99),
    ]);
    expect(result.monthly.single.label, 'Spotify');
    expect(result.monthly.single.charges, 3);
  });
}
