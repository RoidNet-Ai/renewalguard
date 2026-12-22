/// Reading a CSV the way a bank writes one, without assuming a layout.
///
/// A statement export is a report saved as CSV, not a data file. The header can
/// sit under a summary block (Bank of America writes four lines of account
/// summary, a blank line, then `Date,Description,Amount,Running Bal.`). A row
/// can carry one more field than the header (Chase checking). Fields can be
/// quoted with a comma inside them (amounts of 1,000 and up). Wells Fargo ships
/// no header row at all. And the separator follows the decimal mark: a file
/// that writes 1.234,56 cannot also use the comma to separate columns, so it
/// uses semicolons.
///
/// None of that is malformed, so this reader accepts all of it and leaves what
/// the columns mean to the mapping step, where the person confirms it once.
///
/// The layouts are the published ones collected in
/// booksready.org/bank-statement-csv-format (CC BY 4.0) and
/// statementsmith.com/formats/bank-statement-csv.
library;

/// A parsed file, exactly as it was written.
class CsvTable {
  CsvTable(this.rows, {required this.delimiter, required this.hadBom});

  /// Every row the file had, including the ones above the header and the
  /// totals at the bottom. Reading a row is not the same as accepting it: the
  /// extractor keeps only rows whose date and amount both parse.
  final List<List<String>> rows;

  /// The separator the file turned out to use: `,`, `;`, a tab or `|`.
  final String delimiter;

  /// True when the file started with a byte-order mark, which Excel writes and
  /// which would otherwise become part of the first column's name.
  final bool hadBom;

  int get width => rows.fold(
        0,
        (widest, row) => row.length > widest ? row.length : widest,
      );

  bool get isEmpty => rows.isEmpty || rows.every((r) => r.every((c) => c.trim().isEmpty));

  List<String> rowAt(int index) =>
      index >= 0 && index < rows.length ? rows[index] : const <String>[];

  String cell(int row, int column) {
    final cells = rowAt(row);
    return column >= 0 && column < cells.length ? cells[column].trim() : '';
  }
}

const List<String> _candidateDelimiters = <String>[',', ';', '\t', '|'];

/// The separator the file actually uses.
///
/// Counting the candidates over the first lines and taking the most frequent
/// one is not enough on its own: a European file has commas too, one per
/// decimal. What separates them is consistency, so the score is the median
/// count per line plus how many lines agree with that median. A European file
/// scores 3 or 4 semicolons on nearly every line and one or two commas on the
/// lines that carry a decimal; the semicolon wins on both terms.
String sniffDelimiter(String text) {
  final lines = _firstLines(text, 40);
  var best = ',';
  var bestScore = -1.0;
  for (final delimiter in _candidateDelimiters) {
    final counts = <int>[];
    for (final line in lines) {
      final count = _countOutsideQuotes(line, delimiter);
      if (count > 0) counts.add(count);
    }
    if (counts.isEmpty) continue;
    counts.sort();
    final median = counts[counts.length ~/ 2];
    final agreeing = counts.where((c) => c == median).length / counts.length;
    final score = median * 2.0 + agreeing * 10.0;
    if (score > bestScore) {
      bestScore = score;
      best = delimiter;
    }
  }
  return best;
}

List<String> _firstLines(String text, int limit) {
  final out = <String>[];
  final buffer = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length && out.length < limit; i++) {
    final ch = text[i];
    if (ch == '"') inQuotes = !inQuotes;
    if (!inQuotes && ch == '\n') {
      out.add(buffer.toString());
      buffer.clear();
      continue;
    }
    buffer.write(ch);
  }
  if (buffer.isNotEmpty && out.length < limit) out.add(buffer.toString());
  return out;
}

int _countOutsideQuotes(String line, String delimiter) {
  var count = 0;
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      inQuotes = !inQuotes;
      continue;
    }
    if (!inQuotes && ch == delimiter) count++;
  }
  return count;
}

/// Reads the whole file.
///
/// Quote handling follows what the format actually promises: a field that
/// starts with a quote runs to the closing quote, a doubled quote inside it is
/// one literal quote, and a separator or newline inside it is text. Everything
/// else is taken as written, including the odd trailing field Chase adds to
/// every data row.
CsvTable parseCsv(String input) {
  final hadBom = input.startsWith('\ufeff');
  final text = hadBom ? input.substring(1) : input;
  final delimiter = sniffDelimiter(text);

  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var i = 0;

  while (i < text.length) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      cell.write(ch);
      i++;
      continue;
    }
    if (ch == '"' && cell.isEmpty) {
      inQuotes = true;
      i++;
      continue;
    }
    if (ch == delimiter) {
      row.add(cell.toString());
      cell.clear();
      i++;
      continue;
    }
    if (ch == '\r') {
      i++;
      continue;
    }
    if (ch == '\n') {
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
      i++;
      continue;
    }
    cell.write(ch);
    i++;
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return CsvTable(rows, delimiter: delimiter, hadBom: hadBom);
}
