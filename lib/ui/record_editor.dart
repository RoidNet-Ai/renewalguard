import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/ads/ad_slots.dart';
import '../core/reminders.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import '../data/store.dart';
import 'paywall.dart';

class RecordEditorPage extends StatefulWidget {
  const RecordEditorPage({super.key, this.record});
  final Map<String, dynamic>? record;

  @override
  State<RecordEditorPage> createState() => _RecordEditorPageState();
}

class _RecordEditorPageState extends State<RecordEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, dynamic> _values = {};
  bool _saving = false;

  bool get _isNew => widget.record == null;
  bool _initialised = false;

  // The fields are built from the app's spec, which lives above this page in an
  // InheritedNotifier. Reading it in initState is forbidden - the element is
  // not mounted yet, so in debug the page throws before its first frame and in
  // release it never subscribes, leaving a language change invisible here.
  // didChangeDependencies runs once before build and may depend on it.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final record = widget.record;
    final spec = AppScope.of(context).spec;
    for (final field in spec.fields) {
      final initial = record?[field.id];
      if (field.isNumber) {
        _text[field.id] = TextEditingController(
          text: initial == null ? '' : '$initial',
        );
      } else if (field.type == 'text' || field.type == 'note') {
        _text[field.id] = TextEditingController(
          text: initial == null ? '' : '$initial',
        );
      } else if (field.isDate) {
        _values[field.id] = initial;
      } else if (field.isChoice) {
        _values[field.id] =
            initial ??
            (field.options.isNotEmpty ? field.options.first.id : null);
      } else if (field.isBool) {
        _values[field.id] = initial == true;
      } else if (field.isPhoto) {
        _values[field.id] = initial;
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(FieldSpec field) async {
    final now = clock.now();
    final initial = parseDate(_values[field.id]) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _values[field.id] = isoDate(picked));
  }

  Future<void> _pickPhoto(FieldSpec field) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
    );
    if (file != null) setState(() => _values[field.id] = file.path);
  }

  Future<void> _save() async {
    final c = AppScope.of(context);
    final s = c.strings;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_isNew && c.atFreeLimit) {
      await showPaywall(context, atLimit: true);
      return;
    }
    setState(() => _saving = true);
    // Editing the worked example is not editing it in place: the example stays
    // as it was, and what the person typed becomes their own record with its own
    // id. Otherwise Clear would wipe their work, or the example would silently
    // turn into a record they did not make.
    final fromExample =
        widget.record != null && AppController.isExampleRecord(widget.record!);
    final record = <String, dynamic>{
      ...?widget.record,
      if (fromExample) ...{
        'id': clock.now().microsecondsSinceEpoch.toString(),
      } else
        'id':
            widget.record?['id'] ??
            clock.now().microsecondsSinceEpoch.toString(),
      'createdAt': widget.record?['createdAt'] ?? clock.now().toIso8601String(),
      'updatedAt': clock.now().toIso8601String(),
    };
    if (fromExample) record.remove('example');
    for (final field in c.spec.fields) {
      if (field.isNumber) {
        final raw = _text[field.id]?.text.trim() ?? '';
        record[field.id] = raw.isEmpty ? null : num.tryParse(raw);
      } else if (field.type == 'text' || field.type == 'note') {
        record[field.id] = _text[field.id]?.text.trim() ?? '';
      } else {
        record[field.id] = _values[field.id];
      }
    }
    await c.saveRecord(record);
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
    // Saving is a natural break: the interstitial is counted here, not at a tap.
    unawaited(Ads.atBreak());
    unawaited(_syncReminders(c, asked: record[c.spec.record.dueField] != null));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.t('saved'))));
  }

  /// Reminders follow the person's own dates; the permission is asked the
  /// first time a record with a due date is saved, in context.
  Future<void> _syncReminders(AppController c, {required bool asked}) async {
    if (asked) await Reminders.ensurePermission();
    final plan = Reminders.plan(
      records: c.records,
      dueField: c.spec.record.dueField,
      titleOf: (r) => '${r[c.spec.record.titleField] ?? ''}',
      bodyOf: (r, due, daysBefore) => daysBefore == 0
          ? 'Today: ${r[c.spec.record.titleField] ?? ''}'
          : 'In $daysBefore days: ${r[c.spec.record.titleField] ?? ''}',
    );
    await Reminders.reschedule(plan);
  }

  Future<void> _delete() async {
    final c = AppScope.of(context);
    final s = c.strings;
    final id = widget.record?['id'];
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('deleteTitle')),
        content: Text(s.t('deleteBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.t('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await c.deleteRecord('$id');
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew
              ? '${s.t('addRecord')} · ${c.spec.record.one(arabic)}'
              : s.t('editRecord'),
        ),
        actions: [
          if (!_isNew)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: s.t('delete'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            for (final field in c.spec.fields) ...[
              _buildField(context, c, field),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                s.t(
                  widget.record != null &&
                          AppController.isExampleRecord(widget.record!)
                      ? 'startFromExample'
                      : 'save',
                ),
              ),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s.t('cancel')),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              s.t('storedOnPhone'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(BuildContext context, AppController c, FieldSpec field) {
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final label = field.label(c.arabic);

    if (field.isBool) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: theme.textTheme.titleMedium),
        value: _values[field.id] == true,
        onChanged: (value) => setState(() => _values[field.id] = value),
      );
    }

    if (field.isDate) {
      final date = parseDate(_values[field.id]);
      return InkWell(
        onTap: () => _pickDate(field),
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
          ),
          child: Text(
            date == null ? c.strings.t('pickDate') : formatDate(date, c.arabic),
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    if (field.isChoice) {
      return DropdownButtonFormField<String>(
        initialValue: _values[field.id] as String?,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in field.options)
            DropdownMenuItem(
              value: option.id,
              child: Text(option.label(c.arabic)),
            ),
        ],
        onChanged: (value) => setState(() => _values[field.id] = value),
      );
    }

    if (field.isPhoto) {
      final path = _values[field.id];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (path is String && path.isNotEmpty && File(path).existsSync())
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(path), height: 160, fit: BoxFit.cover),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(field),
                icon: const Icon(Icons.photo_outlined, size: 20),
                label: Text(c.strings.t('choosePhoto')),
              ),
              if (path is String && path.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() => _values[field.id] = null),
                  child: Text(c.strings.t('removePhoto')),
                ),
              ],
            ],
          ),
        ],
      );
    }

    if (field.type == 'note') {
      return TextFormField(
        controller: _text[field.id],
        maxLines: 4,
        decoration: InputDecoration(
          labelText: label,
          hintText: field.hint(c.arabic),
          alignLabelWithHint: true,
        ),
      );
    }

    return TextFormField(
      controller: _text[field.id],
      keyboardType: field.isNumber ? TextInputType.number : TextInputType.text,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: label,
        hintText: field.hint(c.arabic),
        suffixText: field.unit(c.arabic).isEmpty ? null : field.unit(c.arabic),
        prefixText: field.isMoney ? currencySymbols[c.currency] : null,
        filled: true,
        fillColor: p.cardDeep,
      ),
      validator: (value) {
        if (field.required && (value == null || value.trim().isEmpty)) {
          return c.strings.t('requiredField');
        }
        if (field.isNumber && value != null && value.trim().isNotEmpty) {
          if (num.tryParse(value.trim()) == null) {
            return c.strings.t('requiredField');
          }
        }
        return null;
      },
    );
  }
}
