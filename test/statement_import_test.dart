// The reader against the published layouts, not against a shape invented here.
//
// Each fixture below is written the way that bank's own export writes it: Chase
// splits its two exports by account type, Bank of America puts summary lines
// above the header and quotes its thousands, Revolut and N26 write ISO dates
// with a time, HSBC splits money into Paid Out and Paid In, Monzo keeps the time
// in its own column, Wells Fargo writes no header row at all, and a German
// export separates with semicolons and writes a decimal comma.
import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/statement/csv.dart';
import 'package:renewalguard/core/statement/statement.dart';

const _chaseCard = '''Transaction Date,Post Date,Description,Category,Type,Amount,Memo
01/12/2026,01/13/2026,POS DEBIT SPOTIFY AB 1234,Entertainment,Sale,-11.99,
01/20/2026,01/21/2026,NETFLIX.COM,Entertainment,Sale,-15.49,
''';

const _chaseChecking = '''Details,Posting Date,Description,Amount,Type,Balance,Check or Slip #
DEBIT,01/12/2026,POS DEBIT SPOTIFY AB 1234,-11.99,DEBIT_CARD,1200.00,
''';

const _bofa = '''Description,,Summary Amt.
Beginning balance as of 02/01/2026,,"3,410.22"
Total credits,,"2,875.00"
Total debits,,"-1,386.47"
Ending balance as of 02/28/2026,,"4,898.75"
Date,Description,Amount,Running Bal.
02/01/2026,Beginning balance as of 02/01/2026,,"3,410.22"
02/03/2026,NETFLIX.COM,-15.49,"3,394.73"
''';

const _revolut = '''Type,Product,Started Date,Completed Date,Description,Amount,Fee,Currency,State,Balance
CARD_PAYMENT,Current,2026-09-01 10:00:00,2026-09-02 08:12:00,Spotify,-11.99,0.00,USD,COMPLETED,1200.00
CARD_PAYMENT,Current,2026-09-03 10:00:00,2026-09-04 08:12:00,Declined Co,-50.00,0.00,USD,DECLINED,1200.00
EXCHANGE,Current,2026-09-05 10:00:00,2026-09-05 10:00:01,EUR to USD,-100.00,0.00,USD,COMPLETED,1100.00
CARD_PAYMENT,Current,2026-09-06 10:00:00,,Pending Co,-9.00,0.00,USD,PENDING,1091.00
''';

const _n26 = '''Booking Date,Value Date,Partner Name,Partner Iban,Type,Payment Reference,Account Name,Amount (EUR),Original Amount,Original Currency,Exchange Rate
2026-09-01,2026-09-01,Netflix,DE89370400440532013000,Card Payment,Netflix,Main,-15.49,-15.49,EUR,1.00
''';

const _monzo = '''Transaction ID,Date,Time,Type,Name,Emoji,Category,Amount,Currency,Notes and # Tags,Address,Receipt,Description,Category split,Money Out,Money In
tx_0001,01/02/2026,12:00:00,Direct Debit,Spotify,,Entertainment,-11.99,GBP,,,,,,
''';

const _hsbc = '''Date,Type,Description,Paid Out,Paid In,Balance
01/02/2026,DD,NETFLIX,15.49,,1000.00
05/02/2026,CR,SALARY,,2500.00,3500.00
''';

const _wellsFargo = '''01/02/2026,-15.49,*,,NETFLIX.COM
01/03/2026,-9.00,*,,UBER TRIP
''';

const _german = '''Buchungstag;Verwendungszweck;Betrag
01.02.2026;NETFLIX AB;-15,49
02.02.2026;SPOTIFY AB;-11,99
''';

void main() {
  test('a Chase card export: Transaction Date, Post Date, Memo', () {
    final table = parseCsv(_chaseCard);
    final format = detectFormat(table);
    expect(format.id, 'chase-card');
    expect(format.headerRow, 0);
    final read = readStatement(table, format);
    expect(read.skipped, 0);
    expect(read.rows, hasLength(2));
    // 01/12/2026 in a US export is 12 January, not 1 December.
    expect(read.rows.first.date, DateTime(2026, 1, 12));
    expect(read.rows.first.amount, -11.99);
    expect(read.rows.first.description, 'POS DEBIT SPOTIFY AB 1234');
  });

  test('a Chase checking export is a different layout from the card one', () {
    final table = parseCsv(_chaseChecking);
    final format = detectFormat(table);
    expect(format.id, 'chase-checking');
    final read = readStatement(table, format);
    expect(read.skipped, 0);
    expect(read.rows.single.amount, -11.99);
    expect(read.rows.single.description, 'POS DEBIT SPOTIFY AB 1234');
  });

  test('a Bank of America export: summary lines, quoted thousands', () {
    final table = parseCsv(_bofa);
    final format = detectFormat(table);
    expect(format.id, 'bofa');
    expect(format.headerRow, 5);
    final read = readStatement(table, format);
    // The opening-balance line carries no amount and is reported, not counted.
    expect(read.skipped, 1);
    expect(read.rows, hasLength(1));
    expect(read.rows.single.amount, -15.49);
    expect(parseAmount('"1,234.56"'), 1234.56);
  });

  test('a Revolut export: ISO dates with a time, and rows that moved no money',
      () {
    final table = parseCsv(_revolut);
    final format = detectFormat(table);
    expect(format.id, 'revolut');
    final read = readStatement(table, format);
    // Declined, pending and an exchange between the person's own currencies are
    // in the file and are not charges.
    expect(read.rows, hasLength(1));
    expect(read.skipped, 3);
    expect(read.rows.single.date, DateTime(2026, 9, 1));
    expect(read.rows.single.amount, -11.99);
  });

  test('an N26 export: Booking Date, Partner Name, Amount (EUR)', () {
    final table = parseCsv(_n26);
    final format = detectFormat(table);
    expect(format.id, 'n26');
    final read = readStatement(table, format);
    expect(read.skipped, 0);
    expect(read.rows.single.date, DateTime(2026, 9, 1));
    expect(read.rows.single.description, 'Netflix');
    expect(read.rows.single.amount, -15.49);
  });

  test('a Monzo export: the time is its own column', () {
    final table = parseCsv(_monzo);
    final format = detectFormat(table);
    expect(format.id, 'monzo');
    final read = readStatement(table, format);
    expect(read.rows.single.date, DateTime(2026, 2, 1));
    expect(read.rows.single.amount, -11.99);
  });

  test('an HSBC export: Paid Out and Paid In are two columns', () {
    final table = parseCsv(_hsbc);
    final format = detectFormat(table);
    expect(format.id, 'hsbc');
    final read = readStatement(table, format);
    expect(read.rows, hasLength(2));
    expect(read.rows[0].amount, -15.49);
    expect(read.rows[1].amount, 2500.00);
  });

  test('a Wells Fargo export has no header row at all', () {
    final table = parseCsv(_wellsFargo);
    final format = detectFormat(table);
    expect(format.id, 'no-header');
    expect(format.headerRow, -1);
    final read = readStatement(table, format);
    expect(read.rows, hasLength(2));
    expect(read.rows.first.date, DateTime(2026, 1, 2));
    expect(read.rows.first.description, 'NETFLIX.COM');
    expect(read.rows.first.amount, -15.49);
  });

  test('a German export: semicolons and a decimal comma', () {
    final table = parseCsv(_german);
    expect(table.delimiter, ';');
    final format = detectFormat(table);
    final read = readStatement(table, format);
    expect(read.skipped, 0);
    expect(read.rows, hasLength(2));
    expect(read.rows.first.date, DateTime(2026, 2, 1));
    expect(read.rows.first.description, 'NETFLIX AB');
    expect(read.rows.first.amount, -15.49);
  });

  test('the awkward values an export actually writes', () {
    expect(parseAmount('-15.49'), -15.49);
    expect(parseAmount('(15.49)'), -15.49);
    expect(parseAmount('15.49-'), -15.49);
    expect(parseAmount('15,49'), 15.49);
    expect(parseAmount('1.234,56'), 1234.56);
    expect(parseAmount('1,234.56'), 1234.56);
    expect(parseAmount(r'£15.49'), 15.49);
    expect(parseAmount('15.49 DR'), 15.49);
    expect(parseAmount(''), isNull);
    expect(parseAmount('Payment'), isNull);

    expect(parseDate('01/02/2026 MON', DateOrder.dayFirst), DateTime(2026, 2, 1));
    expect(parseDate('2026-09-01 10:00:00', DateOrder.auto), DateTime(2026, 9, 1));
    expect(parseDate('1 Sep 2026', DateOrder.auto), DateTime(2026, 9, 1));
    expect(parseDate('Sep 1, 2026', DateOrder.auto), DateTime(2026, 9, 1));
    // A month-first order that meets a 25 in the month position swaps itself.
    expect(parseDate('25/12/2026', DateOrder.monthFirst), DateTime(2026, 12, 25));
  });

  test('a column of dates decides its own order', () {
    expect(
      detectDateOrder(['01/02/2026', '25/02/2026'], DateOrder.auto),
      DateOrder.dayFirst,
    );
    expect(
      detectDateOrder(['01/02/2026', '12/25/2026'], DateOrder.dayFirst),
      DateOrder.monthFirst,
    );
    expect(
      detectDateOrder(['01/02/2026'], DateOrder.auto),
      DateOrder.dayFirst,
    );
  });

  test('a mapping survives being remembered per bank', () {
    const mapping = ColumnMapping(
      dateColumn: 0,
      descriptionColumn: 2,
      amountColumn: 5,
      creditColumn: 6,
      moneyOutIsNegative: false,
      order: DateOrder.monthFirst,
    );
    final back = ColumnMapping.fromJson(mapping.toJson())!;
    expect(back.dateColumn, 0);
    expect(back.descriptionColumn, 2);
    expect(back.amountColumn, 5);
    expect(back.creditColumn, 6);
    expect(back.moneyOutIsNegative, isFalse);
    expect(back.order, DateOrder.monthFirst);
  });

  test('a wrong mapping reports the rows it could not read', () {
    final table = parseCsv(_chaseCard);
    final format = detectFormat(table);
    // Point the amount column at the category, which holds no number.
    final wrong = format.withMapping(
      format.mapping.copyWith(amountColumn: 3),
    );
    final read = readStatement(table, wrong);
    expect(read.rows, isEmpty);
    expect(read.skipped, 2,
        reason: 'a file where every row skipped is a wrong mapping, and it has '
            'to say so instead of reporting an empty statement');
  });
}
