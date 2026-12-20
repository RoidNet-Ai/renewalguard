// A statement that was not written around this reader.
//
// The merchants, their prices and how likely each is to be forgotten come from
// a published list of what Americans actually pay for (Substract, "50
// Subscriptions Most Americans Are Paying For Right Now", February 2026), and
// the descriptor strings are the shapes a card network prints: NETFLIX.COM CA,
// APPLE.COM/BILL, AUDIBLE*AB1CD2EF3, AMZN Mktp US*2K4LM9, WHOLEFDS MKT 10234.
// None of them was chosen because the normaliser happens to handle it.
//
// Fourteen months of a Chase card export, with the charges a statement also
// carries and must not mistake for subscriptions: groceries, rides, one-off
// Amazon orders, a refund, and a quarterly charge that is not monthly.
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

/// One row per month for fourteen months, with the descriptor each merchant
/// actually prints.
List<String> _statement() {
  final lines = <String>[];
  for (var i = 0; i < 14; i++) {
    final year = 2025 + ((5 + i) ~/ 12);
    final month = (5 + i) % 12 + 1;
    // Monthly, from the published list.
    lines.add(_row(year, month, 14, 'NETFLIX.COM NETFLIX.COM CA', -17.99));
    lines.add(_row(year, month, 6, 'DISNEY PLUS', -15.99));
    lines.add(_row(year, month, 3, 'SPOTIFY USA', -11.99));
    lines.add(_row(year, month, 21, 'AUDIBLE*AB1CD2EF3', -14.95));
    lines.add(_row(year, month, 12, 'APPLE.COM/BILL', -2.99));
    lines.add(_row(year, month, 8, 'GOOGLE *ONE', -9.99));
    lines.add(_row(year, month, 27, 'DROPBOX*2A3B4C', -11.99));
    lines.add(_row(year, month, 5, 'ADOBE *CREATIVE CLOUD', -59.99));
    lines.add(_row(year, month, 17, 'PELOTON*APP', -12.99));
    lines.add(_row(year, month, 25, 'CALM.COM', -10.99));
    lines.add(_row(year, month, 9, 'NYTIMES DIGITAL SUB', -10.50));
    lines.add(_row(year, month, 11, 'CANVA*PRO', -15.00));
    // A charge that rose once, nine months in.
    lines.add(_row(year, month, 19, 'HULU', i < 9 ? -18.99 : -19.99));
    // Not subscriptions: groceries, rides, one-off orders.
    lines.add(_row(year, month, 4, 'WHOLEFDS MKT 10234', -(60 + i * 7).toDouble()));
    lines.add(_row(year, month, 16, 'UBER *TRIP', -(9 + i % 5).toDouble()));
    lines.add(_row(year, month, 22, 'AMZN Mktp US*2K4LM9', -(15 + i * 3).toDouble()));
  }
  // Annual, twelve months apart.
  lines.add(_row(2025, 7, 15, 'AMAZON PRIME*2X9K1', -139.00));
  lines.add(_row(2026, 7, 15, 'AMAZON PRIME*2X9K1', -139.00));
  // Quarterly: a real repeat, but not a monthly or an annual one.
  lines.add(_row(2025, 8, 1, 'NORTON 360', -7.49));
  lines.add(_row(2025, 11, 1, 'NORTON 360', -7.49));
  lines.add(_row(2026, 2, 1, 'NORTON 360', -7.49));
  lines.add(_row(2026, 5, 1, 'NORTON 360', -7.49));
  // A refund of a subscription's own amount.
  lines.add(_row(2025, 10, 20, 'NETFLIX.COM', 17.99));
  return lines;
}

void main() {
  test('a statement written by the bank, not by the reader', () {
    final table = parseCsv([_header, ..._statement()].join('\n'));
    final format = detectFormat(table);
    expect(format.id, 'chase-card');
    final read = readStatement(table, format);
    expect(read.skipped, 0);

    final result = detectRecurring(read.rows);

    // ignore: avoid_print
    print('MONTHLY  ${result.monthly.map((s) => '${s.label} ${s.amount.toStringAsFixed(2)}x${s.charges}').join(' | ')}');
    // ignore: avoid_print
    print('ANNUAL   ${result.annual.map((s) => '${s.label} ${s.amount.toStringAsFixed(2)}x${s.charges}').join(' | ')}');
    // ignore: avoid_print
    print('IRREGULAR ${result.irregular.map((s) => '${s.label} ${s.amount.toStringAsFixed(2)}x${s.charges}').join(' | ')}');

    final labels = result.monthly.map((s) => s.label).toSet();
    for (final expected in [
      'Netflix',
      'Disney Plus',
      'Spotify Usa',
      'Audible',
      'Apple',
      'Google One',
      'Dropbox',
      'Adobe Creative Cloud',
      'Peloton App',
      'Calm',
      'Nytimes Digital Sub',
      'Canva Pro',
      'Hulu',
    ]) {
      expect(labels, contains(expected),
          reason: '$expected is a monthly charge in the statement');
    }
    expect(result.monthly, hasLength(13));
    expect(result.annual.single.label, contains('Amazon Prime'));
    expect(result.irregular.map((s) => s.label), contains('Norton'));
    expect(result.irregular, hasLength(1),
        reason: 'groceries, rides and one-off orders are habits, not repeats');

    // The charges that are not subscriptions must not appear.
    for (final decoy in ['Wholefds', 'Uber', 'Amzn', 'Amazon Mktp', 'Norton']) {
      expect(labels.any((l) => l.contains(decoy)), isFalse,
          reason: '$decoy is a one-off purchase, not a charge');
    }
  });
}
