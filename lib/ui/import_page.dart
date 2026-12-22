import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../import/csv_table.dart';
import '../import/detect.dart';
import '../import/statement.dart';
import '../import/statement_store.dart';
import 'paywall.dart';
import 'widgets.dart';

/// The statement the person already has, read on the phone.
///
/// Typing subscriptions into a list only ever finds the ones the person
/// remembers, and the ones they forgot are the whole reason a renewal app is
/// worth opening. This reads the CSV their bank already exports and shows what
/// keeps coming back, without a bank login and without a server.
///
/// Three steps, because each one is a place a wrong guess would be invisible:
/// pick the file, confirm which column is which against a real row from that
/// file, then read what was found.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key, this.testCsv});

  /// A file body handed in by a test, so the whole flow can be run without a
  /// system file picker. The app never sets this.
  final String? testCsv;

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  StatementStore? _store;
  CsvTable? _table;
  StatementMapping? _mapping;
  String? _error;
  bool _busy = false;
  bool _showingResults = false;
  List<DetectedSeries> _series = const <DetectedSeries>[];
  Set<String> _selected = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    final store = await StatementStore.open();
    if (!mounted) return;
    setState(() => _store = store);
    final handed = widget.testCsv;
    if (handed != null) _load(handed);
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt', 'tsv'],
      );
      // A cancelled pick is not an error.
      if (picked == null) return;
      final bytes = await picked.xFile.readAsBytes();
      if (bytes.isEmpty) {
        if (!mounted) return;
        setState(() => _error = AppScope.of(context).strings.t('importFileError'));
        return;
      }
      // Bank exports are UTF-8, and a Turkish or European file often is not
      // clean UTF-8 in every byte: a lenient decode keeps the merchant names
      // readable instead of failing the whole file.
      _load(utf8.decode(bytes, allowMalformed: true));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = AppScope.of(context).strings.t('importFileError'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _load(String text) {
    final table = parseCsv(text);
    if (table.isEmpty) {
      setState(() => _error = AppScope.of(context).strings.t('importFileError'));
      return;
    }
    var mapping = guessMapping(table);
    final saved = _store?.mappingFor(mapping.bankKey);
    if (saved != null) mapping = saved;
    setState(() {
      _table = table;
      _mapping = mapping;
      _error = null;
      _showingResults = false;
    });
  }

  Future<void> _find() async {
    final table = _table;
    final mapping = _mapping;
    if (table == null || mapping == null) return;
    final c = AppScope.of(context);
    final s = c.strings;
    if (mapping.dateColumn < 0 ||
        (mapping.amountColumn < 0 && !mapping.usesDebitCredit)) {
      setState(() => _error = s.t('importColumnsNeeded'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = _store;
    if (store != null) await store.saveMapping(mapping);
    final extract = extractCharges(table, mapping);
    final found = detectSeries(
      extract.charges,
      dismissed: store?.dismissed() ?? const <String>{},
      kindOverrides: store?.kinds() ?? const <String, SeriesKind>{},
      records: c.records,
      titleField: c.spec.record.titleField,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _showingResults = true;
      _series = found;
      _selected = <String>{
        for (final series in found)
          if (addedByDefault(series) && series.matchedRecordId == null) series.key,
      };
    });
  }

  Future<void> _dismiss(DetectedSeries series) async {
    final c = AppScope.of(context);
    final s = c.strings;
    setState(() {
      _series = _series.where((other) => other.key != series.key).toList();
      _selected.remove(series.key);
    });
    await _store?.dismiss(series.key);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s.t('importDismissed')),
        action: SnackBarAction(
          label: s.t('undo'),
          onPressed: () async {
            await _store?.restore(series.key);
            if (!mounted) return;
            setState(() => _series = [..._series, series]
              ..sort((a, b) => a.key.compareTo(b.key)));
          },
        ),
      ),
    );
  }

  Future<void> _relabel(DetectedSeries series, SeriesKind kind) async {
    final next = kind == SeriesKind.recurring ? SeriesKind.monthly : SeriesKind.recurring;
    setState(() {
      _series = [
        for (final other in _series)
          other.key == series.key ? other.withKind(next) : other,
      ];
      if (next == SeriesKind.recurring) {
        _selected.remove(series.key);
      } else if (series.matchedRecordId == null) {
        _selected.add(series.key);
      }
    });
    await _store?.setKind(series.key, next);
  }

  Future<void> _add() async {
    final c = AppScope.of(context);
    final s = c.strings;
    final chosen = _series.where((series) => _selected.contains(series.key)).toList();
    if (chosen.isEmpty) return;
    if (c.atFreeLimit) {
      await showPaywall(context);
      return;
    }
    setState(() => _busy = true);
    final now = clock.now();
    var added = 0;
    for (var i = 0; i < chosen.length; i++) {
      final series = chosen[i];
      final next = series.nextCharge;
      if (next == null) continue;
      final record = <String, dynamic>{
        'id': '${now.microsecondsSinceEpoch}-$i',
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        c.spec.record.titleField: series.label,
        c.spec.record.amountField: series.amount,
        c.spec.record.dateField: isoDate(next),
      };
      final cycleField = c.spec.record.groupField;
      if (c.spec.field(cycleField) != null) {
        record[cycleField] =
            series.kind == SeriesKind.annual ? 'yearly' : 'monthly';
      }
      if (c.spec.field('status') != null) record['status'] = 'active';
      final doneField = c.spec.record.doneField;
      if (doneField.isNotEmpty && c.spec.field(doneField) != null) {
        record[doneField] = false;
      }
      if (c.spec.field('trial') != null) record['trial'] = false;
      if (c.spec.field('note') != null) record['note'] = '';
      await c.saveRecord(record);
      await _store?.link(series.key, '${record['id']}');
      added++;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.tn('importAdded', added))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('importTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          if (_error != null) ...[
            SectionCard(
              color: p.accentSoft,
              child: Text(_error!, style: theme.textTheme.bodyMedium?.copyWith(color: p.accent)),
            ),
            const SizedBox(height: 12),
          ],
          if (_showingResults) ..._results(c) else ..._mappingStep(c),
        ],
      ),
    );
  }

  List<Widget> _mappingStep(AppController c) {
    final s = c.strings;
    final table = _table;
    final mapping = _mapping;

    if (table == null || mapping == null) {
      return [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.t('importIntro'), style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.upload_file_outlined, size: 20),
                label: Text(s.t('importPick')),
              ),
              const SizedBox(height: 8),
              Text(s.t('importPickHint'), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ];
    }

    final resolved = resolvedMapping(table, mapping);
    final sample = _sampleRow(table, resolved);
    final columns = [for (var i = 0; i < table.width; i++) i];

    return [
      SectionCard(
        title: s.t('importMapTitle'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('importMapBody'), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            _columnPicker(
              label: s.t('importDateColumn'),
              value: mapping.dateColumn,
              columns: columns,
              onChanged: (value) => setState(
                () => _mapping = mapping.copyWith(dateColumn: value),
              ),
            ),
            const SizedBox(height: 10),
            _columnPicker(
              label: s.t('importDescriptionColumn'),
              value: mapping.descriptionColumn,
              columns: columns,
              onChanged: (value) => setState(
                () => _mapping = mapping.copyWith(descriptionColumn: value),
              ),
            ),
            const SizedBox(height: 10),
            _columnPicker(
              label: mapping.usesDebitCredit
                  ? s.t('importDebitColumn')
                  : s.t('importAmountColumn'),
              value: mapping.usesDebitCredit ? mapping.debitColumn : mapping.amountColumn,
              columns: columns,
              onChanged: (value) => setState(
                () => _mapping = mapping.usesDebitCredit
                    ? mapping.copyWith(debitColumn: value)
                    : mapping.copyWith(amountColumn: value),
              ),
            ),
            if (mapping.usesDebitCredit) ...[
              const SizedBox(height: 10),
              _columnPicker(
                label: s.t('importCreditColumn'),
                value: mapping.creditColumn,
                columns: columns,
                onChanged: (value) =>
                    setState(() => _mapping = mapping.copyWith(creditColumn: value)),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(s.t('importDayFirst')),
                  selected: resolved.dateOrder == DateOrder.dayFirst,
                  onSelected: (_) => setState(
                    () => _mapping = mapping.copyWith(dateOrder: DateOrder.dayFirst),
                  ),
                ),
                ChoiceChip(
                  label: Text(s.t('importMonthFirst')),
                  selected: resolved.dateOrder == DateOrder.monthFirst,
                  onSelected: (_) => setState(
                    () => _mapping = mapping.copyWith(dateOrder: DateOrder.monthFirst),
                  ),
                ),
              ],
            ),
            if (!mapping.usesDebitCredit)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: mapping.outIsNegative,
                onChanged: (value) =>
                    setState(() => _mapping = mapping.copyWith(outIsNegative: value)),
                title: Text(s.t('importOutNegative')),
                subtitle: Text(s.t('importOutNegativeHint')),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: s.t('importSample'),
        child: sample == null
            ? Text(s.t('importSampleBroken'), style: Theme.of(context).textTheme.bodyMedium)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sampleLine(s.t('importSampleDate'), formatDate(sample.date, c.arabic)),
                  _sampleLine(
                    s.t('importSampleAmount'),
                    formatAmount(sample.amount, c.currency, arabic: c.arabic),
                  ),
                  _sampleLine(s.t('importSampleDescription'), sample.description),
                ],
              ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.upload_file_outlined, size: 20),
              label: Text(s.t('importPick')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: _busy ? null : _find,
              child: Text(s.t('importFind')),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _sampleLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            Expanded(
              child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
            ),
          ],
        ),
      );

  Widget _columnPicker({
    required String label,
    required int value,
    required List<int> columns,
    required ValueChanged<int> onChanged,
  }) {
    return DropdownButtonFormField<int>(
      initialValue: value >= 0 ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final column in columns)
          DropdownMenuItem<int>(
            value: column,
            child: Text(
              _columnLabel(column),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (chosen) {
        if (chosen != null) onChanged(chosen);
      },
    );
  }

  String _columnLabel(int index) {
    final table = _table;
    final mapping = _mapping;
    if (table == null || mapping == null) return '$index';
    if (mapping.headerRow >= 0) {
      final header = table.cell(mapping.headerRow, index);
      if (header.isNotEmpty) return header;
    }
    return '${index + 1}';
  }

  /// The first row of the person's own file that reads with this mapping, which
  /// is what makes a wrong date order or a wrong sign visible before anything
  /// is detected from it.
  StatementRow? _sampleRow(CsvTable table, StatementMapping mapping) {
    final first = mapping.headerRow >= 0 ? mapping.headerRow + 1 : 0;
    for (var i = first; i < table.rows.length && i < first + 40; i++) {
      final row = readRow(table, mapping, i);
      if (row != null) return row;
    }
    return null;
  }

  List<Widget> _results(AppController c) {
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final subscriptions = _series.where((x) => x.kind != SeriesKind.recurring).toList();
    final repeats = _series.where((x) => x.kind == SeriesKind.recurring).toList();
    final fresh = subscriptions.where((x) => x.matchedRecordId == null).length;

    return [
      PageHeader(
        kicker: s.t('importResultsKicker'),
        title: s.t('importResultsTitle'),
        subtitle: fresh > 0 ? s.tn('importFound', fresh) : null,
      ),
      const SizedBox(height: 14),
      if (_series.isEmpty)
        SectionCard(
          child: EmptyState(
            title: s.t('importFoundNone'),
            body: s.t('importFoundNoneBody'),
            icon: Icons.search_off,
          ),
        )
      else ...[
        if (subscriptions.isNotEmpty)
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final series in subscriptions) _row(c, series),
              ],
            ),
          ),
        if (repeats.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: s.t('importRecurringTitle'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('importRecurringBody'), style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                for (final series in repeats) _row(c, series),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || _selected.isEmpty ? null : _add,
          icon: const Icon(Icons.check, size: 20),
          label: Text(s.tn('importAdd', _selected.length)),
        ),
        const SizedBox(height: 8),
        Text(
          s.t('storedOnPhone'),
          style: theme.textTheme.bodySmall?.copyWith(color: p.inkSoft),
        ),
      ],
    ];
  }

  Widget _row(AppController c, DetectedSeries series) {
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final tracked = series.matchedRecordId != null;
    final price = series.priceChanged
        ? s.t('importPriceWas', {
            'old': formatAmount(series.previousAmount!, c.currency, arabic: c.arabic),
            'new': formatAmount(series.amount, c.currency, arabic: c.arabic),
          })
        : formatAmount(series.amount, c.currency, arabic: c.arabic);
    final next = series.nextCharge;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tracked)
            const SizedBox(width: 4)
          else
            Checkbox(
              value: _selected.contains(series.key),
              onChanged: (value) => setState(() {
                if (value == true) {
                  _selected.add(series.key);
                } else {
                  _selected.remove(series.key);
                }
              }),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(series.label, style: theme.textTheme.titleMedium),
                // The string the bank actually wrote, so the cleaned name above
                // can always be checked against it.
                Text(
                  series.rawSample,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: p.inkSoft),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(price, style: theme.textTheme.bodyMedium?.copyWith(color: p.primary)),
                    if (next != null)
                      Text(
                        s.t('importNextCharge', {'date': formatDate(next, c.arabic)}),
                        style: theme.textTheme.bodySmall,
                      ),
                    if (tracked)
                      Pill(text: s.t('importAlready'), tone: PillTone.quiet)
                    else
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          series.kind == SeriesKind.recurring
                              ? s.t('importKindRecurring')
                              : s.t('importKindSubscription'),
                        ),
                        onPressed: () => _relabel(series, series.kind),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: s.t('importNotSub'),
            onPressed: () => _dismiss(series),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
    );
  }
}
