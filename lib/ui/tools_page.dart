import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import '../data/store.dart';
import 'statement_page.dart';
import 'widgets.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        PageHeader(
          kicker: s.t('toolsTitle'),
          title: s.t('tabTools'),
          subtitle: s.t('toolsIntro'),
        ),
        const SizedBox(height: 16),
        SectionCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.receipt_long),
            title: Text(s.t('stmtTitle')),
            subtitle: Text(s.t('stmtIntro')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const StatementPage()),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (c.spec.tools.isEmpty)
          SectionCard(
            child: EmptyState(
              title: s.t('toolsTitle'),
              body: s.t('toolsIntro'),
              icon: Icons.calculate_outlined,
            ),
          )
        else
          for (final tool in c.spec.tools) ...[
            SectionCard(
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ToolPage(tool: tool)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.calculate_outlined, color: p.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tool.title(arabic), style: theme.textTheme.titleMedium),
                          if (tool.body(arabic).isNotEmpty) ...[
                            const SizedBox(height: 3),
                            // The whole sentence: a calculator that explains
                            // itself in a line the reader cannot finish is a
                            // calculator they have to guess at.
                            Text(
                              tool.body(arabic),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: p.inkSoft),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class ToolPage extends StatefulWidget {
  const ToolPage({super.key, required this.tool});
  final ToolSpec tool;

  @override
  State<ToolPage> createState() => _ToolPageState();
}

class _ToolPageState extends State<ToolPage> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, DateTime> _dates = {};
  final Map<String, String> _choices = {};

  @override
  void initState() {
    super.initState();
    for (final input in widget.tool.inputs) {
      if (input.type == 'number') {
        _controllers[input.id] = TextEditingController();
      } else if (input.type == 'choice') {
        _choices[input.id] =
            input.options.isNotEmpty ? input.options.first.id : '';
      } else if (input.type == 'date') {
        _dates[input.id] = DateTime.now();
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _number(String id) {
    final raw = _controllers[id]?.text.trim() ?? '';
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  double? _choiceValue(String id) {
    final value = _choices[id];
    if (value == null) return null;
    return double.tryParse(value);
  }

  ({double? value, String suffix}) _compute() {
    final tool = widget.tool;
    final numbers = [
      for (final input in tool.inputs)
        input.type == 'choice' ? _choiceValue(input.id) : _number(input.id),
    ];
    final allPresent = numbers.every((n) => n != null);
    if (!allPresent) return (value: null, suffix: '');
    final values = numbers.cast<double>();
    double value;
    switch (tool.formula) {
      case 'multiply':
        value = values.fold<double>(1, (a, b) => a * b) * tool.factor;
      case 'percent':
        value = values.length >= 2 ? values[0] * values[1] / 100 : values[0];
      case 'divide':
        value = values.length >= 2 && values[1] != 0
            ? values[0] / values[1]
            : 0;
      case 'subtract':
        value = values.length > 1
            ? values[0] - values.skip(1).fold<double>(0, (a, b) => a + b)
            : values[0];
      case 'yield':
        value = values.length >= 2 && values[1] != 0
            ? values[0] / values[1] * 100
            : 0;
      case 'daysBetween':
        final first = _dates[tool.inputs[0].id];
        final second = _dates[tool.inputs[1].id];
        value = (first != null && second != null)
            ? second.difference(first).inDays.toDouble()
            : 0;
      default:
        value = values.fold<double>(0, (a, b) => a + b) * tool.factor;
    }
    return (value: value, suffix: tool.unit);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;
    final tool = widget.tool;
    final computed = _compute();

    String formatted(double value) {
      if (tool.unit == 'money') return formatAmount(value, c.currency);
      if (tool.unit == 'days') return '${value.round()} ${s.t('days')}';
      return value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(2);
    }

    return Scaffold(
      appBar: AppBar(title: Text(tool.title(arabic))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          if (tool.body(arabic).isNotEmpty)
            Text(tool.body(arabic), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          for (final input in tool.inputs) ...[
            if (input.type == 'number')
              TextField(
                controller: _controllers[input.id],
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: input.label(arabic)),
              )
            else if (input.type == 'choice')
              DropdownButtonFormField<String>(
                initialValue: _choices[input.id],
                decoration: InputDecoration(labelText: input.label(arabic)),
                items: [
                  for (final option in input.options)
                    DropdownMenuItem(
                      value: option.id,
                      child: Text(option.label(arabic)),
                    ),
                ],
                onChanged: (value) => setState(() => _choices[input.id] = value ?? ''),
              )
            else
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dates[input.id] ?? DateTime.now(),
                    firstDate: DateTime(DateTime.now().year - 10),
                    lastDate: DateTime(DateTime.now().year + 10),
                  );
                  if (picked != null) setState(() => _dates[input.id] = picked);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: input.label(arabic),
                    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
                  ),
                  child: Text(
                    formatDate(_dates[input.id] ?? DateTime.now(), arabic),
                  ),
                ),
              ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tool.resultLabel(arabic), style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                Text(
                  computed.value == null
                      ? s.t('inputsMissing')
                      : formatted(computed.value!),
                  style: theme.textTheme.headlineMedium?.copyWith(color: p.primary),
                ),
              ],
            ),
          ),
          if (tool.note(arabic).isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(tool.note(arabic), style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
