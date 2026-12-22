import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/l10n.dart';
import '../core/renewal_plan.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../ui/record_editor.dart';
import '../ui/record_view.dart';
import '../ui/widgets.dart';

/// Money leaving: the next eight weeks as bars, so the shape of the month is
/// visible before the charges arrive.
class SignaturePage extends StatelessWidget {
  const SignaturePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);

    final active = c.records.where((r) {
      final status = '${r['status'] ?? ''}';
      return status != 'cancelled' && status != 'paused';
    }).toList();

    final weeks = List<num>.filled(8, 0);
    final counts = List<int>.filled(8, 0);
    for (final r in active) {
      final d = parseDate(r[c.spec.record.dateField]);
      if (d == null) continue;
      final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
      if (diff < 0 || diff >= 56) continue;
      final week = diff ~/ 7;
      weeks[week] = weeks[week] + c.amountOf(r);
      counts[week] = counts[week] + 1;
    }
    final maxWeek = weeks.fold<num>(0, (a, b) => b > a ? b : a);
    final next30 = weeks.take(5).fold<num>(0, (a, b) => a + b);
    // The renewals inside the window, in date order, so the total can be
    // checked against the list underneath it.
    final in30 = active.where((r) {
      final d = parseDate(r[c.spec.record.dateField]);
      if (d == null) return false;
      final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
      return diff >= 0 && diff <= 30;
    }).toList()
      ..sort((a, b) {
        final da = parseDate(a[c.spec.record.dateField])!;
        final db = parseDate(b[c.spec.record.dateField])!;
        return da.compareTo(db);
      });
    final upcoming = c.upcoming(days: 60);

    // What a year of the same subscriptions costs. A monthly and a yearly
    // charge are not comparable numbers until both are a year, and the line
    // under the figure shows each one multiplied out, so it can be checked.
    final plan = renewalPlan(
      c.records,
      now: now,
      titleField: c.spec.record.titleField,
      amountField: c.spec.record.amountField,
      dateField: c.spec.record.dateField,
      cycleField: 'cycle',
      statusField: 'status',
      trialField: 'trial',
      parse: parseDate,
    );
    final yearParts = <String>[];
    for (final r in c.records) {
      final status = '${r['status'] ?? ''}';
      if (status == 'cancelled' || status == 'paused') continue;
      final amount = c.amountOf(r);
      if (amount <= 0) continue;
      final mult = cyclePerYear('${r['cycle'] ?? 'yearly'}');
      yearParts.add(mult > 1
          ? '${formatAmount(amount, c.currency)} × $mult'
          : formatAmount(amount, c.currency));
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const RecordEditorPage()),
        ),
        icon: const Icon(Icons.add),
        label: Text(s.t('addRecord')),
      ),
      body: fabSafeBody(ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          PageHeader(kicker: c.spec.name(arabic), title: s.t('leavingTitle')),
          const SizedBox(height: 6),
          Text(s.t('leavingBody'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 18),
          SectionCard(
            child: Row(
              children: [
                Expanded(
                  child: Figure(
                    value: formatAmount(next30, c.currency),
                    label: s.t('next30'),
                    size: 28,
                  ),
                ),
                Expanded(
                  child: Figure(
                    value: '${active.length}',
                    label: s.t('activeCount'),
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
          if (in30.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                s.t('next30Reconcile', {
                  'formula': bidiIsolated(
                    '${in30.map((r) => formatAmount(c.amountOf(r), c.currency)).join(' + ')}'
                    ' = ${formatAmount(next30, c.currency)}',
                  ),
                }),
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Figure(
                  value: formatAmount(plan.yearCents / 100, c.currency),
                  label: s.t('yearOfThis'),
                  size: 26,
                ),
                if (yearParts.length > 1) ...[
                  const SizedBox(height: 6),
                  Text(
                    s.t('yearReconcile', {
                      'formula': bidiIsolated(
                        '${yearParts.join(' + ')} = '
                        '${formatAmount(plan.yearCents / 100, c.currency)}',
                      ),
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 6),
                Text(s.t('yearNote'), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: s.t('eightWeeks'),
            child: SizedBox(
              height: 132,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 8; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              weeks[i] == 0
                                  ? ''
                                  : formatAmount(weeks[i], c.currency),
                              maxLines: 1,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 9,
                                color: p.inkSoft,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              height: maxWeek == 0
                                  ? 4
                                  : 8 + (weeks[i] / maxWeek) * 78,
                              decoration: BoxDecoration(
                                color: counts[i] == 0 ? p.cardDeep : p.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${i + 1}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: p.inkSoft,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(s.t('nextCharges'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (upcoming.isEmpty)
            SectionCard(
              child: EmptyState(
                title: s.t('homeEmptyTitle'),
                body: s.t('homeEmptyBody'),
                icon: Icons.event_available,
              ),
            )
          else
            SectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final record in upcoming.take(6))
                    RecordTile(
                      record: record,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RecordEditorPage(record: record),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          SectionCard(
            child: Text(s.t('leavingHint'), style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    ));
  }
}
