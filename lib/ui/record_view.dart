import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/store.dart';

String recordTitle(AppController c, Map<String, dynamic> record) {
  final field = c.spec.record.titleField;
  final value = '${record[field] ?? ''}'.trim();
  if (value.isNotEmpty) return value;
  for (final f in c.spec.fields) {
    if (f.type == 'text' || f.type == 'choice') {
      final candidate = '${record[f.id] ?? ''}'.trim();
      if (candidate.isNotEmpty) {
        if (f.isChoice) {
          for (final option in f.options) {
            if (option.id == candidate) return option.label(c.arabic);
          }
        }
        return candidate;
      }
    }
  }
  return c.spec.record.one(c.arabic);
}

String recordSubtitle(AppController c, Map<String, dynamic> record) {
  final parts = <String>[];
  final date = parseDate(record[c.spec.record.dateField]);
  if (date != null) parts.add(formatDate(date, c.arabic));
  final groupField = c.spec.record.groupField;
  if (groupField.isNotEmpty) {
    final raw = '${record[groupField] ?? ''}'.trim();
    if (raw.isNotEmpty) {
      // A group that is a choice holds an option id ("me", "kitchen", "venue"),
      // and an id printed on a row is the same defect as a missing string: the
      // reader gets the database, not the app. Show the option's own label.
      final fields = c.spec.fields.where((f) => f.id == groupField).toList();
      final options = fields.isEmpty ? null : fields.first.options;
      final match = options?.where((o) => o.id == raw).toList() ?? const [];
      parts.add(match.isEmpty ? raw : match.first.label(c.arabic));
    }
  }
  return parts.join(' · ');
}

/// How far a dated record is from today, in the words the app uses.
String dueLabel(AppController c, Map<String, dynamic> record) {
  final date = parseDate(record[c.spec.record.dateField]);
  if (date == null) return '';
  final s = c.strings;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = day.difference(today).inDays;
  if (diff < 0) return s.t('overdue');
  if (diff == 0) return s.t('today');
  if (diff == 1) return s.t('tomorrow');
  return s.t('dueIn', {'n': '$diff'});
}

class RecordTile extends StatelessWidget {
  const RecordTile({
    super.key,
    required this.record,
    required this.onTap,
    this.showAmount = true,
  });

  final Map<String, dynamic> record;
  final VoidCallback onTap;
  final bool showAmount;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final subtitle = recordSubtitle(c, record);
    final amount = c.amountOf(record);
    final hasAmount = c.spec.record.amountField.isNotEmpty &&
        record[c.spec.record.amountField] != null;
    final done = c.isDone(record);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: done ? p.primarySoft : p.cardDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                done ? Icons.check : Icons.description_outlined,
                size: 20,
                color: done ? p.primary : p.inkSoft,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recordTitle(c, record),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (showAmount && hasAmount) ...[
              const SizedBox(width: 8),
              Text(
                formatAmount(amount, c.currency),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
