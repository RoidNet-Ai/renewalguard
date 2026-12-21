import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/import/csv_table.dart';
import 'package:renewalguard/import/detect.dart';
import 'package:renewalguard/import/merchant.dart';
import 'package:renewalguard/import/statement.dart';
import 'package:renewalguard/import/statement_store.dart';

/// The same year of charges, written the four ways real banks export it.
///
/// The corpus is synthetic on purpose: a real statement is somebody's money,
/// and these layouts are documented publicly (booksready.org/
/// bank-statement-csv-format and statementsmith.com/formats/bank-statement-csv
/// collect them), so nothing here needed a bank login or a person's file.
///
/// What the four files hold, all of them:
///
/// * Netflix, monthly, 9.99 for six months and then 12.99 for six: a price
///   rise, which is one subscription at two amounts and not two subscriptions.
/// * Spotify, monthly, already typed into the app by hand.
/// * A gym, monthly, which the person dismissed last time.
/// * Adobe, yearly, charged a year apart and re-quoted at a higher price.
/// * A barber, every three weeks or so, and a supermarket: repeats, not
///   subscriptions.
/// * A monthly transfer to savings, a salary, two bus-card top-ups and two
///   one-off purchases, none of which is a subscription.
const List<String> _layouts = <String>[
  'chase_checking.csv', // comma, MM/DD/YYYY, negative amounts, quoted, newest first
  'eu_semicolon.csv', // semicolons, DD.MM.YYYY, (9,99), summary lines above the header
  'uk_debit_credit.csv', // comma, DD/MM/YYYY, separate Debit and Credit columns
  'card_debit_credit.csv', // ISO dates, two columns, both positive
];

final DateTime _today = DateTime(2026, 12, 21);

List<DetectedSeries> _detect(
  String file, {
  Set<String> dismissed = const <String>{},
  List<Map<String, dynamic>> records = const <Map<String, dynamic>>[],
}) {
  final table = parseCsv(File('test/corpus/$file').readAsStringSync());
  final mapping = guessMapping(table);
  final extract = extractCharges(table, mapping);
  return detectSeries(
    extract.charges,
    dismissed: dismissed,
    records: records,
    titleField: 'service',
    today: _today,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the same statement in four published layouts', () {
    for (final file in _layouts) {
      test(file, () {
        final series = _detect(file);
        final byKey = <String, DetectedSeries>{
          for (final one in series) one.key: one,
        };

        // Nothing invented: six merchants repeat, and the transfer, the salary,
        // the top-ups and the one-offs are not among them.
        expect(
          byKey.keys.toSet(),
          <String>{
            'NETFLIX',
            'SPOTIFY',
            'FITNESS FIRST ISTANBUL',
            'ADOBE CREATIVE CLOUD',
            'KUAFOR ALI',
            'MIGROS TICARET',
          },
          reason: '$file found ${byKey.keys}',
        );

        // The price rise is ONE subscription at two amounts.
        final netflix = byKey['NETFLIX']!;
        expect(netflix.kind, SeriesKind.monthly);
        expect(netflix.chargeCount, 12);
        expect(netflix.history.length, 2);
        expect(netflix.history.first.amount, closeTo(9.99, 0.001));
        expect(netflix.history.last.amount, closeTo(12.99, 0.001));
        expect(netflix.priceChanged, isTrue);

        // The yearly one, found from two charges twelve months apart.
        final adobe = byKey['ADOBE CREATIVE CLOUD']!;
        expect(adobe.kind, SeriesKind.annual);
        expect(adobe.chargeCount, 2);
        expect(adobe.nextCharge, DateTime(2027, 11, 18));

        // The shop and the barber are repeats: shown apart, and not ticked.
        expect(byKey['KUAFOR ALI']!.kind, SeriesKind.recurring);
        expect(byKey['MIGROS TICARET']!.kind, SeriesKind.recurring);
        expect(addedByDefault(byKey['KUAFOR ALI']!), isFalse);
        expect(addedByDefault(byKey['MIGROS TICARET']!), isFalse);
        expect(addedByDefault(netflix), isTrue);
      });
    }
  });

  test('a dismissed merchant stays dismissed on the next import', () {
    final gym = merchantKey('FITNESS FIRST ISTANBUL');
    expect(_detect('chase_checking.csv').map((s) => s.key), contains(gym));

    final afterDismissal = _detect('chase_checking.csv', dismissed: {gym});
    expect(afterDismissal.map((s) => s.key), isNot(contains(gym)));
    // And the rest of the statement still reads.
    expect(afterDismissal.map((s) => s.key), contains('NETFLIX'));
  });

  test('a subscription already typed in is recognised, not listed twice', () {
    final series = _detect(
      'chase_checking.csv',
      records: <Map<String, dynamic>>[
        {'id': 'hand-1', 'service': 'Spotify'},
        {'id': 'hand-2', 'service': 'Amazon Prime'},
      ],
    );
    final spotify = series.firstWhere((s) => s.key == 'SPOTIFY');
    expect(spotify.matchedRecordId, 'hand-1');

    // A different subscription from the same brand is not a match.
    final netflix = series.firstWhere((s) => s.key == 'NETFLIX');
    expect(netflix.matchedRecordId, isNull);
  });

  test('the confirmed mapping is remembered for that bank', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = await StatementStore.open();
    final table = parseCsv(File('test/corpus/chase_checking.csv').readAsStringSync());
    final mapping = guessMapping(table);
    expect(store.mappingFor(mapping.bankKey), isNull);

    await store.saveMapping(mapping.copyWith(outIsNegative: false, dateOrder: DateOrder.monthFirst));
    final saved = store.mappingFor(mapping.bankKey);
    expect(saved, isNotNull);
    expect(saved!.outIsNegative, isFalse);
    expect(saved.dateOrder, DateOrder.monthFirst);
    expect(saved.dateColumn, mapping.dateColumn);
  });

  test('the file is read, not guessed at', () {
    // The three shapes a single amount can take.
    expect(readMoney('-24.50', DecimalStyle.dot)!.value, closeTo(24.50, 0.001));
    expect(readMoney('-24.50', DecimalStyle.dot)!.negative, isTrue);
    expect(readMoney('(24,50)', DecimalStyle.comma)!.negative, isTrue);
    expect(readMoney('(24,50)', DecimalStyle.comma)!.value, closeTo(24.50, 0.001));
    expect(readMoney('1.234,56', DecimalStyle.comma)!.value, closeTo(1234.56, 0.001));
    expect(readMoney('1,234.56', DecimalStyle.dot)!.value, closeTo(1234.56, 0.001));
    expect(readMoney('24.50-', DecimalStyle.dot)!.negative, isTrue);
    expect(readMoney('24,50 TL', DecimalStyle.comma)!.value, closeTo(24.50, 0.001));
    expect(readMoney('', DecimalStyle.dot), isNull);
    expect(readMoney('Total', DecimalStyle.dot), isNull);

    // The date orders the exports above actually use.
    expect(readDate('2023-02-21', DateOrder.auto), DateTime(2023, 2, 21));
    expect(readDate('05.01.2026', DateOrder.dayFirst), DateTime(2026, 1, 5));
    expect(readDate('01/05/2026', DateOrder.monthFirst), DateTime(2026, 1, 5));
    expect(readDate('12 Jan 2026', DateOrder.auto), DateTime(2026, 1, 12));
    expect(readDate('Jan 12, 2026', DateOrder.auto), DateTime(2026, 1, 12));
    expect(readDate('31/02/2026', DateOrder.dayFirst), isNull);
    expect(readDate('not a date', DateOrder.auto), isNull);

    // And the separator, which follows the decimal mark.
    expect(sniffDelimiter('Datum;Beschreibung;Betrag\n05.01.2026;KAFFEE;(24,50)'), ';');
    expect(sniffDelimiter('Date,Description,Amount\n01/05/2026,COFFEE,-24.50'), ',');
  });

  test('a merchant string is cleaned to a name that groups and reads', () {
    expect(merchantKey('SQ *COFFEE SHOP 1234 SEATTLE WA'), 'COFFEE SHOP SEATTLE');
    expect(merchantKey('NETFLIX.COM 866-579-7172 CA'), 'NETFLIX');
    expect(merchantKey('SPOTIFY AB'), 'SPOTIFY');
    expect(merchantLabel('NETFLIX.COM 866-579-7172 CA'), 'Netflix');
    // Words that say where or how do not make a second merchant.
    expect(merchantNamesAgree('NETFLIX', 'NETFLIX COM'), isTrue);
    expect(merchantNamesAgree('AMAZON', 'AMAZON PRIME'), isFalse);
  });
}
