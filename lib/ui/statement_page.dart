import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart';
import '../core/l10n.dart';
import '../core/statement/csv.dart';
import '../core/statement/detect.dart';
import '../core/statement/memory.dart';
import '../core/statement/statement.dart';
import 'widgets.dart';

/// Reads a statement the person already has and shows the charges that repeat.
///
/// Three steps, and the middle one is the reason the other two are short: the
/// columns are confirmed on a sample row before anything is detected, and the
/// confirmed mapping is remembered for that bank, so the next import of the same
/// bank needs no decision. Nothing is uploaded: the file is read on the phone.
class StatementPage extends StatefulWidget {
  const StatementPage({super.key});

  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  StatementMemory? _memory;
  CsvTable? _table;
  StatementFormat? _format;
  StatementRead? _preview;
  StatementRead? _read;
  DetectionResult? _result;
  ColumnMapping? _draft;
  String? _error;
  bool _busy = false;
  bool _confirmed = false;
  bool _showIrregular = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _memory = StatementMemory(prefs));
    });
  }

  L get _s => AppScope.of(context).strings;

  List<String> get _columns {
    final table = _table;
    if (table == null) return const [];
    final header = table.header;
    final width = table.width;
    return [
      for (var i = 0; i < width; i++)
        i < header.length && header[i].trim().isNotEmpty
            ? header[i].trim()
            : _s.t('stmtColumn', {'n': '${i + 1}'}),
    ];
  }

  Future<void> _pickFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt', 'tsv'],
      );
      if (file == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _busy = false;
          _error = _s.t('stmtFileError');
        });
        return;
      }
      _open(utf8.decode(bytes, allowMalformed: true));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _s.t('stmtFileError');
      });
    }
  }

  Future<void> _pasteText() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s.t('stmtPaste')),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: InputDecoration(hintText: _s.t('stmtPasteHint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(_s.t('stmtConfirm')),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    _open(text);
  }

  void _open(String text) {
    final table = parseCsv(text);
    if (table.rows.isEmpty) {
      setState(() {
        _busy = false;
        _error = _s.t('stmtFileError');
      });
      return;
    }
    final format = detectFormat(table);
    final remembered = _memory?.mappingFor(format.id);
    final mapped = remembered == null ? format : format.withMapping(remembered);
    setState(() {
      _busy = false;
      _error = null;
      _table = table;
      _format = mapped;
      _draft = mapped.mapping;
      _confirmed = remembered != null;
    });
    if (remembered != null) {
      _run(mapped);
    } else {
      _updatePreview(mapped.mapping);
    }
  }

  void _updatePreview(ColumnMapping mapping) {
    final table = _table;
    if (table == null || _format == null) return;
    setState(() {
      _draft = mapping;
      _preview = readStatement(table, _format!.withMapping(mapping));
    });
  }

  void _run(StatementFormat format) {
    final table = _table;
    if (table == null) return;
    final read = readStatement(table, format);
    final result = detectRecurring(
      read.rows,
      dismissed: _memory?.dismissed ?? const <String>{},
      confirmedRenewals: _memory?.confirmedRenewals ?? const <String>{},
    );
    setState(() {
      _format = format;
      _read = read;
      _result = result;
      _confirmed = true;
    });
  }

  Future<void> _confirm() async {
    final format = _format;
    final draft = _draft;
    if (format == null || draft == null) return;
    await _memory?.rememberMapping(format.id, draft);
    if (!mounted) return;
    _run(format.withMapping(draft));
  }

  Future<void> _answerRenewal(AskedRenewal asked, {required bool same}) async {
    if (same) {
      await _memory?.confirmRenewal(asked.id);
    } else {
      await _memory?.dismiss(asked.id);
    }
    if (!mounted) return;
    final format = _format;
    if (format != null) _run(format);
  }

  Future<void> _dismiss(DetectedSeries series) async {
    await _memory?.dismiss(series.id);
    if (!mounted) return;
    final format = _format;
    if (format != null) _run(format);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('stmtTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          if (_busy) const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          if (_table == null) ..._pickSection(theme, s),
          if (_table != null && !_confirmed) ..._mapSection(theme, s),
          if (_table != null && _confirmed) ..._resultsSection(theme, s),
        ],
      ),
    );
  }

  List<Widget> _pickSection(ThemeData theme, L s) => [
        PageHeader(kicker: '', title: s.t('stmtTitle')),
        const SizedBox(height: 6),
        Text(s.t('stmtIntro'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.upload_file),
                title: Text(s.t('stmtChoose')),
                onTap: _pickFile,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.content_paste),
                title: Text(s.t('stmtPaste')),
                onTap: _pasteText,
              ),
            ],
          ),
        ),
      ];

  List<Widget> _mapSection(ThemeData theme, L s) {
    final draft = _draft!;
    final preview = _preview;
    final columns = _columns;
    Widget dropdown({
      required String label,
      required int value,
      required ValueChanged<int?> onChanged,
      bool allowNone = false,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
            initialValue: value < 0 ? null : value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: [
              if (allowNone)
                DropdownMenuItem<int>(value: -1, child: Text(s.t('stmtNoCredit'))),
              for (var i = 0; i < columns.length; i++)
                DropdownMenuItem<int>(value: i, child: Text(columns[i])),
            ],
            onChanged: onChanged,
          ),
        );

    return [
      PageHeader(kicker: '', title: s.t('stmtMapping')),
      const SizedBox(height: 12),
      dropdown(
        label: s.t('stmtDateColumn'),
        value: draft.dateColumn,
        onChanged: (v) => v == null ? null : _updatePreview(draft.copyWith(dateColumn: v)),
      ),
      dropdown(
        label: s.t('stmtDescriptionColumn'),
        value: draft.descriptionColumn,
        onChanged: (v) =>
            v == null ? null : _updatePreview(draft.copyWith(descriptionColumn: v)),
      ),
      dropdown(
        label: s.t('stmtAmountColumn'),
        value: draft.amountColumn,
        onChanged: (v) => v == null ? null : _updatePreview(draft.copyWith(amountColumn: v)),
      ),
      dropdown(
        label: s.t('stmtCreditColumn'),
        value: draft.creditColumn ?? -1,
        allowNone: true,
        onChanged: (v) => v == null
            ? null
            : _updatePreview(v < 0
                ? draft.copyWith(clearCredit: true)
                : draft.copyWith(creditColumn: v)),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.t('stmtMoneyOutNegative')),
        value: draft.moneyOutIsNegative,
        onChanged: (v) => _updatePreview(draft.copyWith(moneyOutIsNegative: v)),
      ),
      const SizedBox(height: 8),
      if (preview != null) _sampleCard(theme, s, preview),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _confirm,
        child: Text(s.t('stmtConfirm')),
      ),
    ];
  }

  Widget _sampleCard(ThemeData theme, L s, StatementRead preview) {
    final first = preview.rows.isEmpty ? null : preview.rows.first;
    final raw = _table!.rows.length > _format!.headerRow + 1
        ? _table!.rows[_format!.headerRow + 1].join(' | ')
        : '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('stmtSampleRow'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(raw, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              first == null
                  ? s.t('stmtSkipped', {'n': '${preview.skipped}'})
                  : '${MaterialLocalizations.of(context).formatShortDate(first.date)}'
                      ' · ${first.description} · ${first.amount.toStringAsFixed(2)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (first != null && preview.skipped > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  s.t('stmtSkipped', {'n': '${preview.skipped}'}),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _resultsSection(ThemeData theme, L s) {
    final result = _result;
    final read = _read;
    if (result == null || read == null) return const [];
    final locale = MaterialLocalizations.of(context);
    Widget tile(DetectedSeries series) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(series.label),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('stmtRawMerchant', {'raw': series.rawMerchant}),
                style: theme.textTheme.bodySmall,
              ),
              if (series.nextExpected != null)
                Text(s.t('stmtNext', {
                  'date': locale.formatShortDate(series.nextExpected!),
                })),
              if (series.priceChanged)
                Text(s.t('stmtPriceChange', {
                  'old': series.prices.first.amount.toStringAsFixed(2),
                  'new': series.prices.last.amount.toStringAsFixed(2),
                })),
            ],
          ),
          trailing: IconButton(
            icon: const Icon(Icons.block),
            tooltip: s.t('stmtNotACharge'),
            onPressed: () => _dismiss(series),
          ),
        );

    return [
      PageHeader(kicker: '', title: s.t('stmtFound')),
      if (result.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(s.t('stmtEmpty'), style: theme.textTheme.bodyMedium),
        ),
      if (result.asked.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(s.t('stmtAskTitle'), style: theme.textTheme.titleMedium),
        Text(s.t('stmtAskBody'), style: theme.textTheme.bodySmall),
        for (final asked in result.asked)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(asked.label, style: theme.textTheme.titleSmall),
                  Text(
                    s.t('stmtRawMerchant', {'raw': asked.rawMerchant}),
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(s.t('stmtAskAmounts', {
                    'old': asked.firstAmount.toStringAsFixed(2),
                    'new': asked.secondAmount.toStringAsFixed(2),
                    'date': locale.formatShortDate(asked.secondDate),
                  })),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => _answerRenewal(asked, same: false),
                        child: Text(s.t('stmtNoDifferent')),
                      ),
                      FilledButton(
                        onPressed: () => _answerRenewal(asked, same: true),
                        child: Text(s.t('stmtYesSame')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
      if (result.monthly.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(s.t('stmtMonthly'), style: theme.textTheme.titleMedium),
        for (final series in result.monthly) tile(series),
      ],
      if (result.annual.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(s.t('stmtAnnual'), style: theme.textTheme.titleMedium),
        for (final series in result.annual) tile(series),
      ],
      if (result.irregular.isNotEmpty) ...[
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.t('stmtShowIrregular')),
          value: _showIrregular,
          onChanged: (v) => setState(() => _showIrregular = v),
        ),
        if (_showIrregular) ...[
          Text(s.t('stmtIrregular'), style: theme.textTheme.titleMedium),
          for (final series in result.irregular) tile(series),
        ],
      ],
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: () => setState(() => _confirmed = false),
        child: Text(s.t('stmtRemap')),
      ),
    ];
  }
}
