import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/ads/banner_ad_bar.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import 'widgets.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                PageHeader(
                  kicker: s.t('reference'),
                  title: s.t('tabLibrary'),
                  subtitle: s.t('libraryIntro'),
                  trailing: Pill(
                    text: s.tn('itemsCount', c.content.itemCount),
                    tone: PillTone.quiet,
                  ),
                ),
                const SizedBox(height: 16),
                for (final chapter in c.content.chapters) ...[
                  SectionCard(
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChapterPage(chapter: chapter),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  chapter.title(arabic),
                                  style: theme.textTheme.titleLarge,
                                ),
                              ),
                              Icon(Icons.chevron_right, color: p.inkSoft),
                            ],
                          ),
                          if (chapter.subtitle(arabic).isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              chapter.subtitle(arabic),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: 12),
                          ProgressLine(
                            value: chapter.taskCount == 0
                                ? 0
                                : c.chapterDone(chapter) / chapter.taskCount,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              // Steps only. A card that says "5 items" on
                              // one side and "13 steps" on the other invites
                              // arithmetic that does not work; the number a
                              // reader wants is how far through the steps
                              // they are.
                              Expanded(
                                child: Text(
                                  // The noun follows the number: three to ten
                                  // takes the plural, eleven and up the
                                  // singular. tn picks the form from the total.
                                  s.tn(
                                    'stepsDone',
                                    chapter.taskCount,
                                    {
                                      'done': '${c.chapterDone(chapter)}',
                                      'total': '${chapter.taskCount}',
                                    },
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
          const BannerAdBar(),
        ],
      ),
    );
  }
}

class ChapterPage extends StatelessWidget {
  const ChapterPage({super.key, required this.chapter});
  final ChapterSpec chapter;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;

    return Scaffold(
      appBar: AppBar(title: Text(chapter.title(arabic))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (chapter.subtitle(arabic).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Text(chapter.subtitle(arabic), style: theme.textTheme.bodyMedium),
            ),
          for (final item in chapter.items)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: p.card,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: p.line),
                ),
              child: Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  title: Text(item.title(arabic), style: theme.textTheme.titleMedium),
                  children: [
                    if (item.body(arabic).isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            item.body(arabic),
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                      ),
                    for (final task in item.tasks)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: c.taskDone(task.id),
                        onChanged: (_) => c.toggleTask(task.id),
                        title: Text(task.label(arabic), style: theme.textTheme.bodyLarge),
                      ),
                  ],
                ),
              ),
                          ),
),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => c.markChapter(chapter, true),
            child: Text(s.t('markAll')),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => c.markChapter(chapter, false),
            child: Text(s.t('resetProgress')),
          ),
        ],
      ),
    );
  }
}
