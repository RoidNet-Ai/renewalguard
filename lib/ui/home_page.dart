import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/ads/banner_ad_bar.dart';
import '../core/theme.dart';
import '../data/store.dart';
import 'artwork.dart';
import 'paywall.dart';
import 'record_editor.dart';
import 'record_view.dart';
import 'records_page.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;
    final records = c.sortedRecords;
    final upcoming = c.upcoming(days: 45);
    final recent = records.take(3).toList();
    final totalTasks = c.content.taskCount;
    final doneTasks = c.totalDone;
    final variant = c.spec.homeVariant;
    final hasMoney = c.spec.record.amountField.isNotEmpty;

    Future<void> addRecord() async {
      if (c.atFreeLimit) {
        await showPaywall(context);
        return;
      }
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const RecordEditorPage()),
      );
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: addRecord,
        icon: const Icon(Icons.add),
        label: Text(s.t('addRecord')),
      ),
      body: fabSafeBody(Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              children: [
                PageHeader(
                  kicker: c.spec.tagline(arabic),
                  title: c.spec.name(arabic),
                ),
                const SizedBox(height: 16),
                if (variant == 'counter')
                  SectionCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 74,
                          height: 74,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: totalTasks == 0 ? 0 : doneTasks / totalTasks,
                                strokeWidth: 7,
                                backgroundColor: p.cardDeep,
                                color: p.primary,
                              ),
                              Text(
                                '$doneTasks',
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.t('homeProgress'),
                                  style: theme.textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(
                                s.t('homeTasksDone', {
                                  'done': '$doneTasks',
                                  'total': '$totalTasks',
                                }),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  HeroArt(
                    motif: c.spec.motif,
                    height: 168,
                    caption: c.spec.tagline(arabic),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SectionCard(
                        child: hasMoney
                            ? Figure(
                                value: formatAmount(c.totalThisMonth(), c.currency),
                                label: s.t('homeThisMonth'),
                                size: 24,
                              )
                            : Figure(
                                value: '${records.length}',
                                label: s.t('yourRecords'),
                                size: 26,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SectionCard(
                        child: Figure(
                          value: '${c.overdueCount()}',
                          label: s.t('overdue'),
                          color: c.overdueCount() > 0 ? p.accent : null,
                          size: 26,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (upcoming.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(s.t('homeUpcoming'),
                            style: theme.textTheme.titleLarge),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RecordsPage(),
                          ),
                        ),
                        child: Text(s.t('homeSeeAll')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Column(
                      children: [
                        for (final record in upcoming.take(4))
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
                  const SizedBox(height: 20),
                ],
                Text(s.t('homeRecent'), style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                if (recent.isEmpty)
                  SectionCard(
                    child: EmptyState(
                      title: s.t('homeEmptyTitle'),
                      body: s.t('homeEmptyBody'),
                      icon: Icons.edit_note,
                      action: FilledButton(
                        onPressed: addRecord,
                        child: Text(s.t('homeAdd')),
                      ),
                    ),
                  )
                else
                  SectionCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Column(
                      children: [
                        for (final record in recent)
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
                const SizedBox(height: 20),
                SectionCard(
                  title: s.t('homeProgress'),
                  trailing: Text(
                    s.t('homeTasksDone', {
                      'done': '$doneTasks',
                      'total': '$totalTasks',
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProgressLine(
                        value: totalTasks == 0 ? 0 : doneTasks / totalTasks,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.t('inLibrary'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const BannerAdBar(),
        ],
      ),
    ));
  }
}
