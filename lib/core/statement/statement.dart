/// What a statement row is, how a column is read, and how a published bank
/// layout is recognised from its header.
///
/// The layouts here are the published ones: Chase's two exports differ by
/// account type (the card file has `Transaction Date`, the checking file
/// `Posting Date` and a balance), Bank of America writes summary lines above
/// the `Date,Description,Amount,Running Bal.` header, Revolut and N26 write ISO
/// dates with a time, HSBC splits money into `Paid Out` and `Paid In`, and
/// Wells Fargo writes no header row at all. The mapping screen exists because a
/// signature can only ever be a guess: the person confirms a sample row before
/// anything is detected.
library;

import 'csv.dart';

enum DateOrder { dayFirst, monthFirst, auto }

class StatementRow {
  const StatementRow({
    required this.date,
    required this.description,
    required this.amount,
    required this.line,
  });

  final DateTime date;
  final String description;

  /// Negative is money leaving the account, positive is money arriving.
  final double amount;

  /// 1-based row number in the file, so a wrong row can be pointed at.
  final int line;

  StatementRow copyWith({double? amount}) => StatementRow(
        date: date,
        description: description,
        amount: amount ?? this.amount,
        line: line,
      );
}

class ColumnMapping {
  const ColumnMapping({
    required this.dateColumn,
    required this.descriptionColumn,
    required this.amountColumn,
    this.creditColumn,
    this.stateColumn,
    this.typeColumn,
    this.moneyOutIsNegative = true,
    this.order = DateOrder.auto,
  });

  final int dateColumn;
  final int descriptionColumn;
  final int amountColumn;

  /// A second money column, as HSBC writes `Paid Out` and `Paid In` side by
  /// side: when it is set, [amountColumn] holds money out and this one money in.
  final int? creditColumn;

  /// A row state column, as Revolut writes `State`: a payment that was
  /// declined, reverted or is still pending moved no money and is not a charge.
  final int? stateColumn;

  /// A row type column, as Revolut writes `Type`: an EXCHANGE moves money
  /// between the person's own currencies and is not spending either.
  final int? typeColumn;

  /// True when money out is written as a negative number, as Chase, Bank of
  /// America, Revolut and N26 do. False for a file that writes spending as a
  /// positive amount, where the reader has to flip the sign itself.
  final bool moneyOutIsNegative;

  final DateOrder order;

  ColumnMapping copyWith({
    int? dateColumn,
    int? descriptionColumn,
    int? amountColumn,
    int? creditColumn,
    bool clearCredit = false,
    int? stateColumn,
    int? typeColumn,
    bool? moneyOutIsNegative,
    DateOrder? order,
  }) =>
      ColumnMapping(
        dateColumn: dateColumn ?? this.dateColumn,
        descriptionColumn: descriptionColumn ?? this.descriptionColumn,
        amountColumn: amountColumn ?? this.amountColumn,
        creditColumn: clearCredit ? null : (creditColumn ?? this.creditColumn),
        stateColumn: stateColumn ?? this.stateColumn,
        typeColumn: typeColumn ?? this.typeColumn,
        moneyOutIsNegative: moneyOutIsNegative ?? this.moneyOutIsNegative,
        order: order ?? this.order,
      );

  Map<String, dynamic> toJson() => {
        'date': dateColumn,
        'description': descriptionColumn,
        'amount': amountColumn,
        if (creditColumn != null) 'credit': creditColumn,
        if (stateColumn != null) 'state': stateColumn,
        if (typeColumn != null) 'type': typeColumn,
        'outNegative': moneyOutIsNegative,
        'order': order.name,
      };

  static ColumnMapping? fromJson(Map<String, dynamic> j) {
    final date = j['date'];
    final desc = j['description'];
    final amount = j['amount'];
    if (date is! int || desc is! int || amount is! int) return null;
    final credit = j['credit'];
    final state = j['state'];
    final type = j['type'];
    return ColumnMapping(
      dateColumn: date,
      descriptionColumn: desc,
      amountColumn: amount,
      creditColumn: credit is int ? credit : null,
      stateColumn: state is int ? state : null,
      typeColumn: type is int ? type : null,
      moneyOutIsNegative: j['outNegative'] is bool ? j['outNegative'] as bool : true,
      order: DateOrder.values.firstWhere(
        (o) => o.name == j['order'],
        orElse: () => DateOrder.auto,
      ),
    );
  }
}

class StatementFormat {
  const StatementFormat({
    required this.id,
    required this.label,
    required this.headerRow,
    required this.mapping,
  });

  /// Stable id, used as the key a person's confirmed mapping is remembered
  /// under. A bank they use again maps the same way.
  final String id;
  final String label;

  /// Index of the header row, or -1 when the file has none.
  final int headerRow;

  final ColumnMapping mapping;

  StatementFormat withMapping(ColumnMapping m) => StatementFormat(
        id: id,
        label: label,
        headerRow: headerRow,
        mapping: m,
      );
}

/// Everything read out of one file.
class StatementRead {
  const StatementRead({required this.rows, required this.skipped, required this.format});

  final List<StatementRow> rows;

  /// Rows the mapping could not turn into a date, a description and an amount.
  /// Reported rather than dropped silently: a file where half the rows skipped
  /// is a wrong mapping, not a short statement.
  final int skipped;

  final StatementFormat format;
}

// ---------------------------------------------------------------------------
// Values

const _monthNames = <String, int>{
  'jan': 1, 'january': 1,
  'feb': 2, 'february': 2,
  'mar': 3, 'march': 3,
  'apr': 4, 'april': 4,
  'may': 5,
  'jun': 6, 'june': 6,
  'jul': 7, 'july': 7,
  'aug': 8, 'august': 8,
  'sep': 9, 'sept': 9, 'september': 9,
  'oct': 10, 'october': 10,
  'nov': 11, 'november': 11,
  'dec': 12, 'december': 12,
};

/// A money cell, or null when it holds no number at all.
///
/// Handles the shapes exports actually use: a currency symbol, a currency code,
/// thousands separators, a decimal comma (German, Turkish and most of Europe),
/// bracket negatives as accounting writes them, a trailing minus, and a
/// trailing DR/CR marker. The sign is the cell's own; whether a negative means
/// spending is the mapping's decision, not this function's.
double? parseAmount(String raw) {
  var s = raw.trim().replaceAll('"', '');
  if (s.isEmpty) return null;
  var negative = false;
  if (s.startsWith('(') && s.endsWith(')')) {
    negative = true;
    s = s.substring(1, s.length - 1);
  }
  s = s.replaceAll(RegExp(r'\s*(DR|CR)$', caseSensitive: false), '');
  if (s.endsWith('-')) {
    negative = true;
    s = s.substring(0, s.length - 1);
  }
  if (s.startsWith('-')) {
    negative = true;
    s = s.substring(1);
  }
  s = s.replaceAll(RegExp(r'[£$€¥₺₹]'), '');
  s = s.replaceAll(
    RegExp(r'\b(GBP|USD|EUR|TRY|SAR|AED|QAR|KWD|CAD|AUD|INR|CHF|SEK|NOK|DKK)\b',
        caseSensitive: false),
    '',
  );
  s = s.replaceAll(RegExp(r'[\s\u00a0]'), '');
  if (s.isEmpty) return null;
  final hasComma = s.contains(',');
  final hasDot = s.contains('.');
  String normalized;
  if (hasComma && hasDot) {
    // Whichever separator comes last is the decimal one: 1.234,56 and 1,234.56
    // are the same number written in two countries.
    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');
    normalized = lastComma > lastDot
        ? s.replaceAll('.', '').replaceAll(',', '.')
        : s.replaceAll(',', '');
  } else if (hasComma) {
    final parts = s.split(',');
    // 12,34 is a decimal comma; 1,234 is a thousands separator.
    final decimalComma = parts.length == 2 && parts[1].length != 3;
    normalized = decimalComma ? s.replaceAll(',', '.') : s.replaceAll(',', '');
  } else {
    normalized = s;
  }
  final value = double.tryParse(normalized);
  if (value == null) return null;
  return negative ? -value : value;
}

/// A date cell, or null when it holds no date this reader knows.
///
/// The day-of-week suffix some UK banks append (`01/02/2026 MON`) is dropped,
/// ISO dates may carry a time, and an ambiguous `01/02/2026` is read in
/// [order]; when the order makes the month impossible the two are swapped, so a
/// file with one European row among American ones still parses.
DateTime? parseDate(String raw, DateOrder order) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  s = s.replaceAll(
    RegExp(r'\s+(MON|TUE|WED|THU|FRI|SAT|SUN)$', caseSensitive: false),
    '',
  );
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T].*)?$').firstMatch(s);
  if (iso != null) {
    return _makeDate(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
  }
  final compact = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(s);
  if (compact != null) {
    return _makeDate(
        int.parse(compact[1]!), int.parse(compact[2]!), int.parse(compact[3]!));
  }
  final numeric =
      RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})(?:[ T].*)?$').firstMatch(s);
  if (numeric != null) {
    final a = int.parse(numeric[1]!);
    final b = int.parse(numeric[2]!);
    var year = int.parse(numeric[3]!);
    if (year < 100) year += 2000;
    var day = order == DateOrder.monthFirst ? b : a;
    var month = order == DateOrder.monthFirst ? a : b;
    if (month > 12 && day <= 12) {
      final swap = day;
      day = month;
      month = swap;
    }
    return _makeDate(year, month, day);
  }
  final dayMonthName =
      RegExp(r'^(\d{1,2})[\s-]+([A-Za-z]{3,9})\.?[\s,-]+(\d{2,4})$').firstMatch(s);
  if (dayMonthName != null) {
    final month = _monthNames[dayMonthName[2]!.toLowerCase()];
    if (month == null) return null;
    var year = int.parse(dayMonthName[3]!);
    if (year < 100) year += 2000;
    return _makeDate(year, month, int.parse(dayMonthName[1]!));
  }
  final monthNameDay =
      RegExp(r'^([A-Za-z]{3,9})\.?\s+(\d{1,2}),?\s+(\d{2,4})$').firstMatch(s);
  if (monthNameDay != null) {
    final month = _monthNames[monthNameDay[1]!.toLowerCase()];
    if (month == null) return null;
    var year = int.parse(monthNameDay[3]!);
    if (year < 100) year += 2000;
    return _makeDate(year, month, int.parse(monthNameDay[2]!));
  }
  return null;
}

DateTime? _makeDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  if (d.month != month) return null;
  return DateTime(d.year, d.month, d.day);
}

/// Whether a column of date cells is day-first or month-first, decided by the
/// cells themselves: a 25 in the first position can only be a day, a 25 in the
/// second can only be a month. When no cell settles it, [fallback] stands.
DateOrder detectDateOrder(Iterable<String> cells, DateOrder fallback) {
  var dayFirst = 0;
  var monthFirst = 0;
  for (final cell in cells) {
    final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})').firstMatch(cell.trim());
    if (m == null) continue;
    final a = int.parse(m[1]!);
    final b = int.parse(m[2]!);
    if (a > 12 && b <= 12) dayFirst++;
    if (b > 12 && a <= 12) monthFirst++;
  }
  if (dayFirst == 0 && monthFirst == 0) {
    return fallback == DateOrder.auto ? DateOrder.dayFirst : fallback;
  }
  return dayFirst >= monthFirst ? DateOrder.dayFirst : DateOrder.monthFirst;
}

// ---------------------------------------------------------------------------
// Formats

int _findHeaderRow(CsvTable table) {
  final limit = table.rows.length < 12 ? table.rows.length : 12;
  for (var i = 0; i < limit; i++) {
    final cells = table.rows[i].map((c) => c.trim().toLowerCase()).toList();
    final date = cells.any((c) =>
        c == 'date' ||
        c.endsWith('date') ||
        c == 'datum' ||
        c == 'buchungstag' ||
        c == 'tarih');
    final money = cells.any((c) =>
        c.contains('amount') ||
        c == 'debit' ||
        c == 'credit' ||
        c == 'paid out' ||
        c == 'paid in' ||
        c == 'money out' ||
        c == 'money in' ||
        c == 'betrag' ||
        c == 'tutar' ||
        c == 'value' ||
        c == 'sum');
    if (date && money) return i;
  }
  return -1;
}

int _col(List<String> header, List<String> names) {
  for (final name in names) {
    final i = header.indexOf(name);
    if (i >= 0) return i;
  }
  for (final name in names) {
    for (var i = 0; i < header.length; i++) {
      if (header[i].startsWith(name)) return i;
    }
  }
  return -1;
}

/// Recognises a published layout from its header row, and falls back to the
/// most likely columns by name when it does not know the bank.
StatementFormat detectFormat(CsvTable table) {
  final headerRow = _findHeaderRow(table);
  if (headerRow < 0) {
    // Wells Fargo writes no header row: date, amount, a marker column, an empty
    // column, then the description.
    return StatementFormat(
      id: 'no-header',
      label: 'No header row',
      headerRow: -1,
      mapping: ColumnMapping(
        dateColumn: 0,
        descriptionColumn: table.width > 4 ? 4 : table.width - 1,
        amountColumn: 1,
        // A file with no header row is a US retail bank export in every sample
        // seen here; the person confirms the sample row before anything is read.
        order: DateOrder.monthFirst,
      ),
    );
  }
  final header =
      table.rows[headerRow].map((c) => c.trim().toLowerCase()).toList();
  bool has(String cell) => header.contains(cell);

  StatementFormat make(
    String id,
    String label,
    ColumnMapping mapping,
  ) =>
      StatementFormat(id: id, label: label, headerRow: headerRow, mapping: mapping);

  // Chase credit card: Transaction Date, Post Date, Description, Category,
  // Type, Amount, Memo. A purchase is negative, a payment positive.
  if (has('transaction date') && has('post date')) {
    return make(
      'chase-card',
      'Chase card',
      ColumnMapping(
        dateColumn: _col(header, ['transaction date']),
        descriptionColumn: _col(header, ['description']),
        amountColumn: _col(header, ['amount']),
        order: DateOrder.monthFirst,
      ),
    );
  }
  // Chase checking: Details, Posting Date, Description, Amount, Type, Balance.
  if (has('posting date') && has('details')) {
    return make(
      'chase-checking',
      'Chase checking',
      ColumnMapping(
        dateColumn: _col(header, ['posting date']),
        descriptionColumn: _col(header, ['description']),
        amountColumn: _col(header, ['amount']),
        order: DateOrder.monthFirst,
      ),
    );
  }
  // Bank of America: Date, Description, Amount, Running Bal., under summary
  // lines that repeat words like "Total credits".
  if (has('running bal.') || has('running bal')) {
    return make(
      'bofa',
      'Bank of America',
      ColumnMapping(
        dateColumn: _col(header, ['date']),
        descriptionColumn: _col(header, ['description']),
        amountColumn: _col(header, ['amount']),
        order: DateOrder.monthFirst,
      ),
    );
  }
  // Revolut: Type, Product, Started Date, Completed Date, Description, Amount,
  // Fee, Currency, State, Balance. ISO dates with a time; minus for money out.
  if (has('started date') && has('state')) {
    return make(
      'revolut',
      'Revolut',
      ColumnMapping(
        dateColumn: _col(header, ['started date', 'completed date']),
        descriptionColumn: _col(header, ['description']),
        amountColumn: _col(header, ['amount']),
        stateColumn: _col(header, ['state']),
        typeColumn: _col(header, ['type']),
        order: DateOrder.auto,
      ),
    );
  }
  // N26: Booking Date, Value Date, Partner Name, ..., Amount (EUR).
  if (has('booking date') && has('partner name')) {
    return make(
      'n26',
      'N26',
      ColumnMapping(
        dateColumn: _col(header, ['booking date', 'value date', 'date']),
        descriptionColumn: _col(header, ['partner name', 'payee']),
        amountColumn: _col(header, ['amount (eur)', 'amount']),
        order: DateOrder.auto,
      ),
    );
  }
  // Monzo: Transaction ID, Date, Time, Type, Name, Emoji, Category, Amount...
  if (has('transaction id') && has('name') && has('emoji')) {
    return make(
      'monzo',
      'Monzo',
      ColumnMapping(
        dateColumn: _col(header, ['date']),
        descriptionColumn: _col(header, ['name']),
        amountColumn: _col(header, ['amount']),
        order: DateOrder.dayFirst,
      ),
    );
  }
  // HSBC UK: Date, Type, Description, Paid Out, Paid In, Balance.
  if (has('paid out') || has('paid in')) {
    return make(
      'hsbc',
      'HSBC',
      ColumnMapping(
        dateColumn: _col(header, ['date']),
        descriptionColumn: _col(header, ['description']),
        amountColumn: _col(header, ['paid out']),
        creditColumn: _col(header, ['paid in']),
        order: DateOrder.dayFirst,
      ),
    );
  }
  // Starling: Date, Counter Party, Reference, Type, Amount (GBP), Balance (GBP).
  if (has('counter party')) {
    return make(
      'starling',
      'Starling',
      ColumnMapping(
        dateColumn: _col(header, ['date']),
        descriptionColumn: _col(header, ['counter party']),
        amountColumn: _col(header, ['amount (gbp)', 'amount']),
        order: DateOrder.dayFirst,
      ),
    );
  }
  // Anything else: the columns whose names say what they hold.
  final date = _col(header, ['date', 'datum', 'tarih', 'buchungstag']);
  final desc = _col(header, [
    'description',
    'name',
    'memo',
    'payee',
    'details',
    'reference',
    'counterparty',
    'counter party',
    'partner',
    'narrative',
    'verwendungszweck',
  ]);
  final amount = _col(header, ['amount', 'betrag', 'value', 'tutar', 'sum']);
  final credit = _col(header, ['paid in', 'money in', 'credit']);
  if (date >= 0 && desc >= 0 && amount >= 0) {
    return make(
      'generic',
      'Statement',
      ColumnMapping(
        dateColumn: date,
        descriptionColumn: desc,
        amountColumn: amount,
        creditColumn: credit >= 0 ? credit : null,
      ),
    );
  }
  // Last resort: the first three columns in order, which the person confirms on
  // the mapping screen before anything is detected.
  return make(
    'unknown',
    'Statement',
    ColumnMapping(
      dateColumn: 0,
      descriptionColumn: header.length > 1 ? 1 : 0,
      amountColumn: header.length > 2 ? 2 : 0,
    ),
  );
}

// ---------------------------------------------------------------------------
// Reading

/// Row states that moved no money, in the words Revolut's own export uses.
const _notSpentStates = <String>{'declined', 'failed', 'reverted', 'pending'};

/// Row types that move money between the person's own accounts.
const _notSpentTypes = <String>{'exchange'};

StatementRead readStatement(CsvTable table, StatementFormat format) {
  final mapping = format.mapping;
  final firstBody = format.headerRow + 1;
  final order = mapping.order == DateOrder.auto
      ? detectDateOrder(
          table.rows.skip(firstBody).map((r) =>
              mapping.dateColumn < r.length ? r[mapping.dateColumn] : ''),
          DateOrder.dayFirst,
        )
      : mapping.order;

  final rows = <StatementRow>[];
  var skipped = 0;
  for (var i = firstBody; i < table.rows.length; i++) {
    final cells = table.rows[i];
    String cell(int index) =>
        index >= 0 && index < cells.length ? cells[index] : '';
    final state = cell(mapping.stateColumn ?? -1).trim().toLowerCase();
    if (state.isNotEmpty && _notSpentStates.contains(state)) {
      skipped++;
      continue;
    }
    final type = cell(mapping.typeColumn ?? -1).trim().toLowerCase();
    if (type.isNotEmpty && _notSpentTypes.contains(type)) {
      skipped++;
      continue;
    }
    final date = parseDate(cell(mapping.dateColumn), order);
    final description = cell(mapping.descriptionColumn).trim();
    double? amount;
    if (mapping.creditColumn != null) {
      final out = parseAmount(cell(mapping.amountColumn));
      final into = parseAmount(cell(mapping.creditColumn!));
      if (out != null && out != 0) {
        amount = -out.abs();
      } else if (into != null && into != 0) {
        amount = into.abs();
      }
    } else {
      final raw = parseAmount(cell(mapping.amountColumn));
      if (raw != null) {
        amount = mapping.moneyOutIsNegative ? raw : -raw;
      }
    }
    if (date == null || amount == null) {
      skipped++;
      continue;
    }
    rows.add(StatementRow(
      date: date,
      description: description,
      amount: amount,
      line: i + 1,
    ));
  }
  return StatementRead(rows: rows, skipped: skipped, format: format);
}
