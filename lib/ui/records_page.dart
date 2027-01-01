import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/ads/ad_slots.dart';
import '../core/billing.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../report/export.dart';
import 'paywall.dart';
import 'record_editor.dart';
import 'import_page.dart';
import 'record_view.dart';
import 'widgets.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key});

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  String _query = '';
  String _filter = 'all';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);

    final choiceField = c.spec.fields.where((f) => f.isChoice).firstOrNull;
    final all = c.sortedRecords;
    final filtered = all.where((record) {
      if (_filter != 'all' && choiceField != null) {
        if ('${record[choiceField.id] ?? ''}' != _filter) return false;
      }
      if (_query.trim().isEmpty) return true;
      final needle = _query.trim().toLowerCase();
      for (final field in c.spec.fields) {
        final value = '${record[field.id] ?? ''}'.toLowerCase();
        if (value.contains(needle)) return true;
      }
      return false;
    }).toList();

    final total = filtered.fold<num>(0, (sum, r) => sum + c.amountOf(r));
    // Committed money is what counts; pending money is real but not yet part of
    // the total, which is the promise a ledger makes. With no commit field the
    // two are the same and nothing changes.
    final commitField = c.spec.record.commitField;
    final committed = commitField.isEmpty
        ? total
        : filtered
              .where((r) => r[commitField] == true)
              .fold<num>(0, (sum, r) => sum + c.amountOf(r));
    final pending = total - committed;
    final hasMoney = c.spec.record.amountField.isNotEmpty;

    Future<void> export({required bool pdf}) async {
      setState(() => _busy = true);
      try {
        final file = pdf
            ? await buildPdfReport(c, filtered)
            : await buildCsvReport(c, filtered);
        if (file == null) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(s.t('exportFailed'))));
          return;
        }
        await shareFile(file, subject: c.spec.name(c.arabic));
        // An export is a finished piece of work: the natural break for an ad.
        unawaited(Ads.atBreak());
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () async {
          final navigator = Navigator.of(context);
          if (c.atFreeLimit) {
            await showPaywall(context, atLimit: true);
            return;
          }
          await navigator.push(
            MaterialPageRoute<void>(builder: (_) => const RecordEditorPage()),
          );
        },
        icon: const Icon(Icons.add),
        label: Text(s.t('addRecord')),
      ),
      body: fabSafeBody(
        Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  PageHeader(
                    kicker: s.t('yourRecords'),
                    title: s.t('tabRecords'),
                    // The count is the list's count, so it counts what the
                    // list shows. It used to count every record and then sit
                    // beside a filter that showed fewer, and the total card
                    // carried a second pill with the filtered number: two
                    // counts on one screen, one of them wrong.
                    trailing: Pill(
                      text: s.tn('recordsCount', filtered.length),
                      tone: PillTone.quiet,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: s.t('searchHint'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (choiceField != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FilterChip(
                          label: s.t('filterAll'),
                          selected: _filter == 'all',
                          onTap: () => setState(() => _filter = 'all'),
                        ),
                        for (final option in choiceField.options)
                          _FilterChip(
                            label: option.label(c.arabic),
                            selected: _filter == option.id,
                            onTap: () => setState(() => _filter = option.id),
                          ),
                      ],
                    ),
                  const SizedBox(height: 14),
                  const _ImportCard(),
                  const SizedBox(height: 14),
                  if (hasMoney && filtered.isNotEmpty)
                    SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // No count pill here. The header already carries the
                          // number of records on the screen, and this card is
                          // the money: the same count twice, one screen apart,
                          // read as two different figures because they sat in
                          // two different shapes.
                          Figure(
                            value: formatAmount(
                              committed,
                              c.currency,
                              arabic: c.arabic,
                            ),
                            label: s.t('total'),
                          ),
                          if (pending != 0) ...[
                            const SizedBox(height: 8),
                            Text(
                              s.t('pendingMoney', {
                                'amount': formatAmount(
                                  pending,
                                  c.currency,
                                  arabic: c.arabic,
                                ),
                              }),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: p.accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  // No summary card when the app keeps no money: the header
                  // pill is already the count, and a card whose whole content is
                  // that count printed it a second time.
                  if (!Billing.isPro.value) ...[
                    SectionCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.t('freeLimitBody', {
                                'n': '${c.spec.freeLimit + c.adBonus}',
                              }),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () async {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    setState(() => _busy = true);
                                    final earned = await Ads.showRewarded();
                                    if (!mounted) return;
                                    setState(() => _busy = false);
                                    if (!earned) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content:
                                              Text(s.t('rewardedUnavailable')),
                                        ),
                                      );
                                      return;
                                    }
                                    await c.grantAdBonus(
                                      AppController.adRewardRecords,
                                    );
                                    if (!mounted) return;
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(s.t('rewardedEarned')),
                                      ),
                                    );
                                  },
                            icon: const Icon(
                              Icons.play_circle_outline,
                              size: 20,
                            ),
                            label: Text(s.t('rewardedOffer')),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  const SizedBox(height: 14),
                  if (filtered.isEmpty)
                    SectionCard(
                      child: EmptyState(
                        title: all.isEmpty
                            ? s.t('noRecordsTitle')
                            : s.t('searchEmpty'),
                        body: all.isEmpty
                            ? s.t('noRecordsBody')
                            : s.t('searchEmptyBody'),
                        icon: all.isEmpty
                            ? Icons.inbox_outlined
                            : Icons.search_off,
                      ),
                    )
                  else
                    SectionCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (final record in filtered)
                            RecordTile(
                              record: record,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      RecordEditorPage(record: record),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  // A native ad sits in the list where a record would, labelled as an ad
                  // in the app's own words: Pro removes it with the rest.
                  NativeAdCard(label: s.t('adLabel')),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => export(pdf: false),
                          icon: const Icon(
                            Icons.table_chart_outlined,
                            size: 20,
                          ),
                          label: Text(s.t('exportCsv')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => export(pdf: true),
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 20,
                          ),
                          label: Text(s.t('exportPdf')),
                        ),
                      ),
                    ],
                  ),
                  if (hasMoney && c.records.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    SectionCard(
                      title: s.t('byGroup'),
                      child: Column(
                        children: [
                          for (final entry in c.groupTotals().entries)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _groupLabel(c, entry.key),
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                  ),
                                  Text(
                                    formatAmount(
                                      entry.value,
                                      c.currency,
                                      arabic: c.arabic,
                                    ),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: p.primary),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The words for a group total's key. The totals are keyed by what is stored -
/// an option id when the group is a choice - so this is the one place a key
/// becomes something to read, and an id with no option falls back to "None"
/// rather than printing itself.
String _groupLabel(AppController c, String key) {
  if (key.isEmpty) return c.strings.t('none');
  final label = c.spec.choiceText(c.spec.record.groupField, key, c.arabic);
  return label.isEmpty ? c.strings.t('none') : label;
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(AppScope.of(context).spec, theme.brightness);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? p.primary : p.line),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected ? Colors.white : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// The way in to reading a statement.
///
/// A list someone types themselves only holds the subscriptions they remember,
/// and the ones they forgot are the reason the list is worth having. This sits
/// on the screen where they look at that list, because a feature nobody finds
/// finds nothing.
class _ImportCard extends StatelessWidget {
  const _ImportCard();

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const ImportPage())),
        child: Row(
          children: [
            Icon(Icons.receipt_long_outlined, size: 22, color: p.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('importEntryTitle'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.t('importEntryBody'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: p.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 20, color: p.inkSoft),
          ],
        ),
      ),
    );
  }
}
