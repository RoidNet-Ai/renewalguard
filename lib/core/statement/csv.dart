/// A CSV reader for bank exports.
///
/// Every bank writes its own shape, so the reader survives the things that
/// actually break an import: a byte-order mark, CRLF endings, quoted fields
/// holding commas (an amount of `"1,234.56"` is one field, not two), doubled
/// quotes inside a name, semicolon or tab delimiters, and preamble lines above
/// the header. It does not decide what a column means; that is [StatementFormat].
library;

class CsvTable {
  CsvTable(this.rows, this.delimiter);

  final List<List<String>> rows;
  final String delimiter;

  List<String> get header => rows.isEmpty ? const <String>[] : rows.first;

  Iterable<List<String>> get body => rows.skip(1);

  int get width => rows.fold<int>(0, (w, r) => r.length > w ? r.length : w);

  /// The header cells with surrounding space and case removed, which is how
  /// every format signature is matched.
  List<String> get normalizedHeader =>
      header.map((c) => c.trim().toLowerCase()).toList();
}

const _delimiters = <String>[',', ';', '\t', '|'];

/// The delimiter the file actually uses: the one that splits the first line
/// with content into the most fields, counting only outside quotes.
String sniffDelimiter(String text) {
  var best = ',';
  var bestCount = 0;
  for (final line in text.split(RegExp(r'\r?\n'))) {
    if (line.trim().isEmpty) continue;
    for (final d in _delimiters) {
      final count = _countOutsideQuotes(line, d);
      if (count > bestCount) {
        bestCount = count;
        best = d;
      }
    }
    if (bestCount > 0) break;
  }
  return best;
}

int _countOutsideQuotes(String line, String delimiter) {
  var inQuotes = false;
  var count = 0;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        i++;
        continue;
      }
      inQuotes = !inQuotes;
      continue;
    }
    if (!inQuotes && c == delimiter) count++;
  }
  return count;
}

/// Parses a CSV file into rows of cells. Rows that are entirely blank are
/// dropped, so a trailing newline does not become a phantom transaction.
CsvTable parseCsv(String input) {
  var text = input;
  if (text.startsWith('\ufeff')) text = text.substring(1);
  final delimiter = sniffDelimiter(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var fieldStarted = false;

  void endField() {
    row.add(field.toString());
    field.clear();
    fieldStarted = false;
  }

  void endRow() {
    endField();
    if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(c);
      }
      continue;
    }
    // A quote opens a field only at its start: a name like Bob's "Shop" keeps
    // its quote instead of swallowing the rest of the line.
    if (c == '"' && !fieldStarted) {
      inQuotes = true;
      fieldStarted = true;
      continue;
    }
    if (c == delimiter) {
      endField();
      continue;
    }
    if (c == '\r') continue;
    if (c == '\n') {
      endRow();
      continue;
    }
    field.write(c);
    fieldStarted = true;
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return CsvTable(rows, delimiter);
}
