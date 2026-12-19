import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import '../data/store.dart';
import 'widgets.dart';

/// The facts that belong to the child rather than to one entry: school,
/// doctor, insurance, emergency contacts. One page, filled once, readable at
/// 2am by either parent - and copyable as a message for whoever is looking
/// after the child tonight, which is the case a two-parent subscription
/// service cannot serve at all.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final profile = c.spec.profile;
    final arabic = c.arabic;

    if (profile == null || profile.groups.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(c.spec.name(arabic))),
        body: const SizedBox.shrink(),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(profile.title(arabic))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          Text(profile.intro(arabic), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          for (final group in profile.groups) ...[
            SectionCard(
              title: group.title(arabic),
              child: Column(
                children: [
                  for (var i = 0; i < group.fields.length; i++) ...[
                    if (i > 0) Divider(color: p.line, height: 1),
                    _ProfileRow(field: group.fields[i]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => _copy(context, c, profile),
            icon: const Icon(Icons.copy_all_outlined, size: 20),
            label: Text(s.t('copyAsText')),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(
    BuildContext context,
    AppController c,
    ProfileSpec profile,
  ) async {
    await Clipboard.setData(ClipboardData(text: profileAsText(c, profile)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(c.strings.t('copied'))));
  }
}

/// The page as one message: what a sitter, a grandparent or the other parent
/// needs, in the order the page shows it, with the empty answers left out.
String profileAsText(AppController c, ProfileSpec profile) {
  final arabic = c.arabic;
  final buffer = StringBuffer('${profile.title(arabic)} — ${c.spec.name(arabic)}');
  for (final group in profile.groups) {
    final filled = [
      for (final f in group.fields)
        if (c.profileValue(f.id).isNotEmpty)
          '${f.label(arabic)}: ${c.profileValue(f.id)}',
    ];
    if (filled.isEmpty) continue;
    buffer.writeln();
    buffer.writeln();
    buffer.writeln('${group.title(arabic)}:');
    for (final line in filled) {
      buffer.writeln('- $line');
    }
  }
  return buffer.toString().trim();
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.field});
  final ProfileFieldSpec field;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final value = c.profileValue(field.id);
    return InkWell(
      onTap: () => _edit(context, c, field),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(field.label(c.arabic), style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  // An empty field shows what belongs in it rather than the
                  // same "not filled in" twenty-eight times: the hint teaches
                  // the answer, and the page stops looking like a blank form.
                  Text(
                    value.isEmpty
                        ? (field.hint(c.arabic).isEmpty
                            ? c.strings.t('notFilled')
                            : field.hint(c.arabic))
                        : value,
                    style: value.isEmpty
                        ? theme.textTheme.bodySmall
                        : theme.textTheme.bodyMedium?.copyWith(color: p.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.edit_outlined, size: 17, color: p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    AppController c,
    ProfileFieldSpec field,
  ) async {
    final controller = TextEditingController(text: c.profileValue(field.id));
    final had = c.profileValue(field.id).isNotEmpty;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(field.label(c.arabic)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: field.isLong ? 4 : 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: field.hint(c.arabic)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(c.strings.t('cancel')),
          ),
          if (had)
            TextButton(
              onPressed: () => Navigator.of(context).pop(''),
              child: Text(c.strings.t('clearField')),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(c.strings.t('save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await c.saveProfileValue(field.id, result);
  }
}
