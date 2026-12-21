/// What a statement's rows mean: which column is the date, which is the amount,
/// and how the file writes a number and a date.
///
/// Nothing here decides that a layout is right. It proposes one, the mapping
/// screen shows the person a parsed sample row from their own file, and what
/// they confirm is remembered per bank. That is what turns "does this bank use
/// dd/mm/yyyy, semicolons and a debit column with parentheses" from a
/// correctness problem into a one-time setup step.
library;

import 'csv_table.dart';

/// Which number in `05/01/2026` is the day.
enum DateOrder { auto, dayFirst, monthFirst, yearFirst }

/// Whether `1.234,56` or `1,234.56` is the number the file means.
enum DecimalStyle { auto, dot, comma }

/// Everything the extractor needs to read one bank's file, and everything the
/// app remembers once the person has confirmed it.
class StatementMapping {
  const StatementMapping({
    required this.headerRow,
    required this.dateColumn,
    required this.descriptionColumn,
    required this.amountColumn,
    required this.debitColumn,
    required this.creditColumn,
    required this.dateOrder,
    required this.decimalStyle,
    required this.outIsNegative,
    required this.bankKey,
  });

  /// The row the column names are on, or -1 when the file has no header row.
  final int headerRow;
  final int dateColumn;
  final int descriptionColumn;

  /// The single signed amount column, or -1 when the file splits money out and
  /// money in into two columns.
  final int amountColumn;
  final int debitColumn;
  final int creditColumn;

  final DateOrder dateOrder;
  final DecimalStyle decimalStyle;

  /// In a single amount column, whether money out is written as a negative
  /// number. Chase, Bank of America and Wells Fargo do; a file that writes
  /// debits as positive numbers needs this off.
  final bool outIsNegative;

  /// The header row, folded to one string. A bank's export keeps its header
  /// between files, so this is what the confirmed mapping is remembered under.
  final String bankKey;

  bool get usesDebitCredit => debitColumn >= 0;

  StatementMapping copyWith({
    int? headerRow,
    int? dateColumn,
    int? descriptionColumn,
    int? amountColumn,
    int? debitColumn,
    int? creditColumn,
    DateOrder? dateOrder,
    DecimalStyle? decimalStyle,
    bool? outIsNegative,
    String? bankKey,
  }) =>
      StatementMapping(
        headerRow: headerRow ?? this.headerRow,
        dateColumn: dateColumn ?? this.dateColumn,
        descriptionColumn: descriptionColumn ?? this.descriptionColumn,
        amountColumn: amountColumn ?? this.amountColumn,
        debitColumn: debitColumn ?? this.debitColumn,
        creditColumn: creditColumn ?? this.creditColumn,
        dateOrder: dateOrder ?? this.dateOrder,
        decimalStyle: decimalStyle ?? this.decimalStyle,
        outIsNegative: outIsNegative ?? this.outIsNegative,
        bankKey: bankKey ?? this.bankKey,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'headerRow': headerRow,
        'dateColumn': dateColumn,
        'descriptionColumn': descriptionColumn,
        'amountColumn': amountColumn,
        'debitColumn': debitColumn,
        'creditColumn': creditColumn,
        'dateOrder': dateOrder.name,
        'decimalStyle': decimalStyle.name,
        'outIsNegative': outIsNegative,
        'bankKey': bankKey,
      };

  static StatementMapping fromJson(Map<String, dynamic> json) => StatementMapping(
        headerRow: _int(json['headerRow'], -1),
        dateColumn: _int(json['dateColumn'], -1),
        descriptionColumn: _int(json['descriptionColumn'], -1),
        amountColumn: _int(json['amountColumn'], -1),
        debitColumn: _int(json['debitColumn'], -1),
        creditColumn: _int(json['creditColumn'], -1),
        dateOrder: _enumByName(DateOrder.values, json['dateOrder'], DateOrder.auto),
        decimalStyle:
            _enumByName(DecimalStyle.values, json['decimalStyle'], DecimalStyle.auto),
        outIsNegative: json['outIsNegative'] != false,
        bankKey: '${json['bankKey'] ?? ''}',
      );
}

int _int(Object? value, int fallback) => value is num ? value.toInt() : fallback;

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

/// One line of the statement, read.
class StatementRow {
  const StatementRow({
    required this.date,
    required this.amount,
    required this.isOutflow,
    required this.description,
  });

  final DateTime date;

  /// The size of the movement, always positive. [isOutflow] says which way.
  final double amount;
  final bool isOutflow;
  final String description;
}

/// What a whole file came to.
class StatementExtract {
  const StatementExtract({
    required this.charges,
    required this.rowsRead,
    required this.moneyIn,
    required this.unreadable,
  });

  /// Money out, only: a salary arriving is not a subscription.
  final List<StatementCharge> charges;
  final int rowsRead;
  final int moneyIn;
  final int unreadable;
}

/// One charge out of the account.
class StatementCharge {
  const StatementCharge({
    required this.date,
    required this.amount,
    required this.description,
  });

  final DateTime date;
  final double amount;

  /// The merchant string exactly as the bank wrote it. It stays visible under
  /// the cleaned name, because the person has to be able to check what the app
  /// decided from.
  final String description;
}

/// A number out of a cell, with the direction the cell carried.
class MoneyReading {
  const MoneyReading(this.value, {required this.negative});

  /// Magnitude only: the sign is [negative].
  final double value;
  final bool negative;
}

/// Reads a money cell the way banks write them: `-24.50`, `(24.50)`,
/// `1.234,56`, `1,234.56`, `24.50-`, `24,50 TL`, `$1,250.00`, `24.50 DB`.
///
/// Returns null for anything that is not a number, so a totals row or a
/// heading costs nothing but a skipped line.
MoneyReading? readMoney(String raw, DecimalStyle style) {
  var s = raw
      .replaceAll('\u00a0', ' ')
      .replaceAll('\u202f', ' ')
      .trim();
  if (s.isEmpty) return null;

  final upper = s.toUpperCase();
  var negative = upper.contains('(') && upper.contains(')');
  if (upper.endsWith(' DB')) {
    negative = true;
    s = s.substring(0, s.length - 3);
  } else if (upper.endsWith(' CR')) {
    s = s.substring(0, s.length - 3);
  }

  final digits = StringBuffer();
  for (final unit in s.codeUnits) {
    final ch = String.fromCharCode(unit);
    if ((unit >= 48 && unit <= 57) || ch == '.' || ch == ',' || ch == '-') {
      digits.write(ch);
    }
  }
  var text = digits.toString();
  if (text.contains('-')) {
    negative = true;
    text = text.replaceAll('-', '');
  }
  if (text.isEmpty) return null;

  final hasDot = text.contains('.');
  final hasComma = text.contains(',');
  String decimal;
  if (hasDot && hasComma) {
    // Whichever comes last is the decimal mark; the other one groups thousands.
    decimal = text.lastIndexOf(',') > text.lastIndexOf('.') ? ',' : '.';
  } else if (hasComma) {
    decimal = style == DecimalStyle.comma
        ? ','
        : style == DecimalStyle.dot
            ? ''
            : (_looksLikeThousands(text, ',') ? '' : ',');
  } else if (hasDot) {
    decimal = style == DecimalStyle.comma
        ? ''
        : style == DecimalStyle.dot
            ? '.'
            : (_looksLikeThousands(text, '.') ? '' : '.');
  } else {
    decimal = '';
  }

  var normalised = text;
  if (decimal == ',') {
    normalised = text.replaceAll('.', '').replaceAll(',', '.');
  } else if (decimal == '.') {
    normalised = text.replaceAll(',', '');
  } else {
    normalised = text.replaceAll('.', '').replaceAll(',', '');
  }
  final value = double.tryParse(normalised);
  if (value == null) return null;
  return MoneyReading(value.abs(), negative: negative);
}

/// `1,234` is a thousand and `1,23` is not, in a file that has not told us
/// which mark it uses.
bool _looksLikeThousands(String text, String separator) {
  final parts = text.split(separator);
  if (parts.length < 2) return false;
  if (parts.length > 2) return true;
  return parts[1].length == 3 && parts[0].length <= 3;
}

const Map<String, int> _monthNumbers = <String, int>{
  'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
  'JUL': 7, 'AUG': 8, 'SEP': 9, 'SEPT': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12,
  'OCAK': 1, 'ŞUBAT': 2, 'SUBAT': 2, 'MART': 3, 'NISAN': 4, 'NİSAN': 4,
  'MAYIS': 5, 'HAZIRAN': 6, 'TEMMUZ': 7, 'AGUSTOS': 8, 'AĞUSTOS': 8,
  'EYLUL': 9, 'EYLÜL': 9, 'EKIM': 10, 'EKİM': 10, 'KASIM': 11, 'ARALIK': 12,
};

/// Reads a date cell in every order the exports above use: `2023-02-21`,
/// `02/05/2026`, `05.01.2026`, `05/01/2026`, `12 Jan 2026`, `Jan 12, 2026`.
///
/// A trailing time is dropped: it is never the part the app needs, and it is
/// the part that differs between banks.
DateTime? readDate(String raw, DateOrder order) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  s = s.split('T').first.trim();
  s = s.replaceFirst(RegExp(r'\s+\d{1,2}:\d{2}(:\d{2})?\s*([AP]M)?$', caseSensitive: false), '');
  s = s.trim();
  if (s.isEmpty) return null;

  // Year first: 2023-02-21, 2023/02/21, 2023.02.21.
  var m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$').firstMatch(s);
  if (m != null) {
    return _date(_atoi(m[1]), _atoi(m[2]), _atoi(m[3]));
  }

  // Day or month first: 05/01/2026, 5.1.26, 05-01-2026.
  m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$').firstMatch(s);
  if (m != null) {
    final a = _atoi(m[1]);
    final b = _atoi(m[2]);
    final year = _year(_atoi(m[3]));
    final bool dayFirst;
    if (order == DateOrder.dayFirst) {
      dayFirst = true;
    } else if (order == DateOrder.monthFirst) {
      dayFirst = false;
    } else if (a > 12) {
      dayFirst = true;
    } else if (b > 12) {
      dayFirst = false;
    } else {
      // Ambiguous in this cell; the column decides (resolveDateOrder).
      dayFirst = true;
    }
    return dayFirst ? _date(year, b, a) : _date(year, a, b);
  }

  // 12 Jan 2026 and 12 January 2026.
  m = RegExp(r'^(\d{1,2})[\s-]+([A-Za-z\u00C0-\u017F]{3,})[\s-]+(\d{2,4})$').firstMatch(s);
  if (m != null) {
    final month = _monthNumbers[m[2]!.toUpperCase()];
    if (month != null) return _date(_year(_atoi(m[3])), month, _atoi(m[1]));
  }

  // Jan 12, 2026.
  m = RegExp(r'^([A-Za-z\u00C0-\u017F]{3,})[\s-]+(\d{1,2}),?[\s-]+(\d{2,4})$').firstMatch(s);
  if (m != null) {
    final month = _monthNumbers[m[1]!.toUpperCase()];
    if (month != null) return _date(_year(_atoi(m[3])), month, _atoi(m[2]));
  }

  // Last resort: an ISO date with a time still attached.
  final parsed = DateTime.tryParse(s);
  if (parsed != null && s.length >= 8 && s.contains('-')) {
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
  return null;
}

int _atoi(String? value) => int.tryParse(value ?? '') ?? 0;

int _year(int value) => value < 100 ? 2000 + value : value;

/// A date that exists: 31/02 is a typo or a misread column, not a charge.
DateTime? _date(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

/// Which order the file's ambiguous dates are in, decided from the file.
///
/// A first number above 12 settles it as day-first and a second number above 12
/// settles it month-first, because only one reading is possible. When no date
/// in the file settles it, the header does: "Transaction Date,Post Date" is a
/// US card export and reads month first; anything else is read day first,
/// which is what every non-US bank above writes.
DateOrder resolveDateOrder(CsvTable table, StatementMapping mapping) {
  if (mapping.dateOrder != DateOrder.auto) return mapping.dateOrder;
  var dayFirst = false;
  var monthFirst = false;
  for (final row in table.rows) {
    if (mapping.dateColumn < 0 || mapping.dateColumn >= row.length) continue;
    final m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$')
        .firstMatch(row[mapping.dateColumn].trim());
    if (m == null) continue;
    final a = _atoi(m[1]);
    final b = _atoi(m[2]);
    if (a > 12) dayFirst = true;
    if (b > 12) monthFirst = true;
  }
  if (dayFirst) return DateOrder.dayFirst;
  if (monthFirst) return DateOrder.monthFirst;
  final header = mapping.headerRow >= 0
      ? table.rowAt(mapping.headerRow).join(' ').toLowerCase()
      : '';
  if (header.contains('transaction date') || header.contains('post date')) {
    return DateOrder.monthFirst;
  }
  return DateOrder.dayFirst;
}

/// Which decimal mark the file uses, counted over its money cells.
DecimalStyle resolveDecimalStyle(CsvTable table, StatementMapping mapping) {
  if (mapping.decimalStyle != DecimalStyle.auto) return mapping.decimalStyle;
  var commas = 0;
  var dots = 0;
  final columns = <int>[
    if (mapping.amountColumn >= 0) mapping.amountColumn,
    if (mapping.debitColumn >= 0) mapping.debitColumn,
    if (mapping.creditColumn >= 0) mapping.creditColumn,
  ];
  for (final row in table.rows) {
    for (final column in columns) {
      if (column >= row.length) continue;
      final cell = row[column];
      if (RegExp(r'\d,\d{1,2}\s*$').hasMatch(cell)) commas++;
      if (RegExp(r'\d\.\d{1,2}\s*$').hasMatch(cell)) dots++;
    }
  }
  return commas > dots ? DecimalStyle.comma : DecimalStyle.dot;
}

/// The mapping with its `auto` answers filled in from the file, so a column is
/// scanned once rather than once per row.
StatementMapping resolvedMapping(CsvTable table, StatementMapping mapping) =>
    mapping.copyWith(
      dateOrder: resolveDateOrder(table, mapping),
      decimalStyle: resolveDecimalStyle(table, mapping),
    );

/// Reads one row with an already-resolved mapping, or null when the row is not
/// a transaction.
StatementRow? readRow(CsvTable table, StatementMapping mapping, int index) {
  final row = table.rowAt(index);
  if (row.isEmpty) return null;
  final dateOrder = mapping.dateOrder;
  final decimalStyle = mapping.decimalStyle;

  DateTime? date;
  if (mapping.dateColumn >= 0 && mapping.dateColumn < row.length) {
    date = readDate(row[mapping.dateColumn], dateOrder);
  }
  if (date == null) return null;

  double amount;
  bool isOutflow;
  if (mapping.usesDebitCredit) {
    final debit = mapping.debitColumn < row.length
        ? readMoney(row[mapping.debitColumn], decimalStyle)
        : null;
    final credit = mapping.creditColumn >= 0 && mapping.creditColumn < row.length
        ? readMoney(row[mapping.creditColumn], decimalStyle)
        : null;
    if (debit != null && debit.value > 0) {
      amount = debit.value;
      isOutflow = true;
    } else if (credit != null && credit.value > 0) {
      amount = credit.value;
      isOutflow = false;
    } else {
      return null;
    }
  } else {
    if (mapping.amountColumn < 0 || mapping.amountColumn >= row.length) return null;
    final money = readMoney(row[mapping.amountColumn], decimalStyle);
    if (money == null || money.value == 0) return null;
    amount = money.value;
    isOutflow = money.negative == mapping.outIsNegative;
  }

  final description = mapping.descriptionColumn >= 0 && mapping.descriptionColumn < row.length
      ? row[mapping.descriptionColumn].trim()
      : '';
  if (description.isEmpty) return null;
  return StatementRow(
    date: date,
    amount: amount,
    isOutflow: isOutflow,
    description: description,
  );
}

/// Every charge out of the account in the file.
StatementExtract extractCharges(CsvTable table, StatementMapping mapping) {
  final charges = <StatementCharge>[];
  var read = 0;
  var moneyIn = 0;
  var unreadable = 0;
  final resolved = resolvedMapping(table, mapping);
  final firstRow = mapping.headerRow >= 0 ? mapping.headerRow + 1 : 0;
  for (var i = firstRow; i < table.rows.length; i++) {
    final row = table.rowAt(i);
    if (row.every((c) => c.trim().isEmpty)) continue;
    final parsed = readRow(table, resolved, i);
    if (parsed == null) {
      unreadable++;
      continue;
    }
    read++;
    if (!parsed.isOutflow) {
      moneyIn++;
      continue;
    }
    charges.add(StatementCharge(
      date: parsed.date,
      amount: parsed.amount,
      description: parsed.description,
    ));
  }
  return StatementExtract(
    charges: charges,
    rowsRead: read,
    moneyIn: moneyIn,
    unreadable: unreadable,
  );
}

// Column guessing ---------------------------------------------------------

const List<String> _dateWords = <String>[
  'date', 'datum', 'buchungstag', 'valuta', 'valor', 'posting', 'posted',
  'tarih', 'data', 'fecha', 'tanggal', 'dato', 'date opération',
];

const List<String> _descriptionWords = <String>[
  'description', 'details', 'payee', 'memo', 'narrative', 'verwendungszweck',
  'beschreibung', 'açıklama', 'aciklama', 'concept', 'descripción', 'descripcion',
  'particulars', 'name', 'merchant',
];

const List<String> _amountWords = <String>[
  'amount', 'betrag', 'tutar', 'monto', 'importe', 'montant', 'valor',
];

const List<String> _debitWords = <String>[
  'debit', 'money out', 'paid out', 'withdrawal', 'withdrawals', 'charge',
  'charges', 'borç', 'borc', 'salida', 'débit', 'debit amount',
];

const List<String> _creditWords = <String>[
  'credit', 'money in', 'paid in', 'deposit', 'deposits', 'alacak', 'entrada',
  'crédit', 'credit amount',
];

const List<String> _balanceWords = <String>[
  'balance', 'running bal', 'saldo', 'bakiye', 'solde', 'saldo contable',
];

int _wordScore(String cell, List<String> words) {
  final lower = cell.toLowerCase().trim();
  if (lower.isEmpty) return 0;
  var best = 0;
  for (final word in words) {
    if (lower == word) return 3;
    if (lower.contains(word)) best = 1;
  }
  return best;
}

/// The row the column names are on, or -1 when the file has none.
///
/// A summary block above the header (Bank of America) carries numbers and
/// labels but no row of column names, so the test is a row that names at least
/// two things this reader knows how to use.
int findHeaderRow(CsvTable table) {
  final limit = table.rows.length < 20 ? table.rows.length : 20;
  for (var i = 0; i < limit; i++) {
    final row = table.rowAt(i);
    var hits = 0;
    for (final cell in row) {
      if (_wordScore(cell, _dateWords) > 0 ||
          _wordScore(cell, _amountWords) > 0 ||
          _wordScore(cell, _debitWords) > 0 ||
          _wordScore(cell, _creditWords) > 0 ||
          _wordScore(cell, _descriptionWords) > 0 ||
          _wordScore(cell, _balanceWords) > 0) {
        hits++;
      }
    }
    if (hits >= 2) return i;
  }
  return -1;
}

/// The column with the most cells that [test] accepts, over the rows below the
/// header.
int _bestColumn(CsvTable table, int fromRow, bool Function(String) test) {
  var best = -1;
  var bestHits = 0;
  for (var column = 0; column < table.width; column++) {
    var hits = 0;
    for (var i = fromRow; i < table.rows.length && i < fromRow + 60; i++) {
      final row = table.rowAt(i);
      if (column < row.length && test(row[column].trim())) hits++;
    }
    if (hits > bestHits) {
      bestHits = hits;
      best = column;
    }
  }
  return bestHits >= 2 ? best : -1;
}

/// The mapping this file most likely needs, before the person confirms it.
///
/// Header names win when there are any, because they say what the column is
/// rather than what it looks like. Everything they do not name is found from
/// the data: a date column is the one whose cells parse as dates, a money
/// column is one whose cells parse as money.
StatementMapping guessMapping(CsvTable table) {
  final header = findHeaderRow(table);
  final fromRow = header >= 0 ? header + 1 : 0;

  var dateColumn = -1;
  var amountColumn = -1;
  var debitColumn = -1;
  var creditColumn = -1;
  var descriptionColumn = -1;
  final descriptionCandidates = <int>[];

  if (header >= 0) {
    final names = table.rowAt(header);
    for (var column = 0; column < names.length; column++) {
      final cell = names[column];
      if (_wordScore(cell, _balanceWords) > 0) continue;
      if (debitColumn < 0 && _wordScore(cell, _debitWords) > 0) {
        debitColumn = column;
        continue;
      }
      if (creditColumn < 0 && _wordScore(cell, _creditWords) > 0) {
        creditColumn = column;
        continue;
      }
      if (amountColumn < 0 && _wordScore(cell, _amountWords) > 0) {
        amountColumn = column;
        continue;
      }
      if (dateColumn < 0 && _wordScore(cell, _dateWords) > 0) {
        dateColumn = column;
        continue;
      }
      if (_wordScore(cell, _descriptionWords) > 0) {
        descriptionCandidates.add(column);
      }
    }
    // "Transaction Date" beats "Post Date": the transaction date is when the
    // money left, which is the date the next charge is counted from.
    for (var column = 0; column < names.length; column++) {
      final lower = names[column].toLowerCase();
      if (lower.contains('transaction') || lower.contains('buchung')) {
        dateColumn = column;
        break;
      }
    }
  }

  if (dateColumn < 0) {
    dateColumn = _bestColumn(table, fromRow, (cell) => readDate(cell, DateOrder.auto) != null);
  }
  if (amountColumn < 0 && debitColumn < 0) {
    // A file with no header row: the money columns are the ones whose cells
    // read as numbers. The rightmost is usually the running balance, so the
    // first one is taken.
    final money = <int>[];
    for (var column = 0; column < table.width; column++) {
      if (column == dateColumn) continue;
      var hits = 0;
      for (var i = fromRow; i < table.rows.length && i < fromRow + 40; i++) {
        final row = table.rowAt(i);
        if (column < row.length &&
            readMoney(row[column], DecimalStyle.auto) != null) {
          hits++;
        }
      }
      if (hits >= 2) money.add(column);
    }
    if (money.isNotEmpty) amountColumn = money.first;
  }
  // The description is the column that carries the most words, not the first
  // one whose name looks right: Chase names its first column "Details", and
  // that column holds DEBIT or CREDIT while the merchant is in "Description".
  // Picking the first match reads the whole statement as one merchant called
  // DEBIT.
  final claimed = <int>{dateColumn, amountColumn, debitColumn, creditColumn};
  final candidates = <int>{
    ...descriptionCandidates,
    for (var column = 0; column < table.width; column++) column,
  }.where((column) => !claimed.contains(column));
  var bestAverage = 0.0;
  for (final column in candidates) {
    var total = 0;
    var seen = 0;
    for (var i = fromRow; i < table.rows.length && i < fromRow + 40; i++) {
      final row = table.rowAt(i);
      if (column >= row.length) continue;
      final cell = row[column].trim();
      if (cell.isEmpty) continue;
      total += cell.length;
      seen++;
    }
    if (seen < 2) continue;
    final average = total / seen;
    if (average > bestAverage) {
      bestAverage = average;
      descriptionColumn = column;
    }
  }

  final outIsNegative = _guessOutIsNegative(table, fromRow, amountColumn);

  return StatementMapping(
    headerRow: header,
    dateColumn: dateColumn,
    descriptionColumn: descriptionColumn,
    amountColumn: debitColumn >= 0 ? -1 : amountColumn,
    debitColumn: debitColumn,
    creditColumn: creditColumn,
    dateOrder: DateOrder.auto,
    decimalStyle: DecimalStyle.auto,
    outIsNegative: outIsNegative,
    bankKey: bankSignature(table, header),
  );
}

/// In a single amount column, whether the negatives are the money going out.
///
/// A statement with both signs is the case that matters: if most of the signed
/// rows are negative, the file is writing debits as minus. A file with no
/// negative at all is a card export that lists purchases as positive, and then
/// the answer is no.
bool _guessOutIsNegative(CsvTable table, int fromRow, int amountColumn) {
  if (amountColumn < 0) return true;
  var negative = 0;
  var positive = 0;
  for (var i = fromRow; i < table.rows.length && i < fromRow + 80; i++) {
    final row = table.rowAt(i);
    if (amountColumn >= row.length) continue;
    final money = readMoney(row[amountColumn], DecimalStyle.auto);
    if (money == null) continue;
    if (money.negative) {
      negative++;
    } else {
      positive++;
    }
  }
  // Most signed rows decide it. One stray negative in a card file is a refund,
  // not the file's way of writing a purchase.
  return negative > positive;
}

/// What a confirmed mapping is remembered under.
String bankSignature(CsvTable table, int headerRow) {
  if (headerRow >= 0) {
    final header = table
        .rowAt(headerRow)
        .map((c) => c.trim().toLowerCase())
        .where((c) => c.isNotEmpty)
        .join('|');
    if (header.isNotEmpty) return header.length > 180 ? header.substring(0, 180) : header;
  }
  return 'no-header:${table.width}:${table.delimiter}';
}
