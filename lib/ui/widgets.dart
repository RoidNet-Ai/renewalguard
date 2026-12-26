import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';

AppSpec _specOf(BuildContext context) => AppScope.of(context).spec;

/// Shared page pieces, so every screen keeps the same rhythm: a small label,
/// a heading, a line of plain text, then cards.

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.subtitle,
    this.trailing,
  });
  final String kicker;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // One line, always: the kicker names the screen, and a screen
              // name that wraps to two lines pushes the title down and makes
              // the page look like it started in the wrong place.
              //
              // And it is not printed when it says what the title under it
              // says: "SETTINGS" over "Settings" is the same word twice, and
              // the eye goes to the bigger one and finds it repeated. The
              // comparison is the one test/label_doubling_test.dart makes, so
              // the guard and the fix cannot drift apart.
              if (!_repeatsTitle(kicker, title)) ...[
                Text(
                  kicker.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: p.primary,
                    fontSize: 11.5,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 5),
              ],
              // The title scales down rather than breaking: a single Arabic word has no
              // space to wrap at, and Flutter breaks it between letters instead.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(title, style: theme.textTheme.headlineMedium),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(subtitle!, style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        // A trailing action can be a word as long as the title, and at 320 dp
        // in a translated language it was pushing the header 18 px past the
        // screen. It shrinks to fit instead of the row growing.
        if (trailing != null)
          // A trailing action takes its own width, capped: without the cap a
          // long one pushes the header past a 320 dp screen, and with a flex
          // it steals half the row and leaves the title in a two-word column.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 148),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: trailing,
            ),
          ),
      ],
    );
  }
}

/// True when the small label says what the heading under it says. Both sides
/// are reduced the same way the doubling test reduces them - case, punctuation
/// and the Arabic letter variants folded - so a label that repeats its title in
/// either language is caught here and not only in the English one.
bool _repeatsTitle(String kicker, String title) {
  String norm(String s) {
    var t = s.toLowerCase();
    t = t
        .replaceAll('\u0623', '\u0627')
        .replaceAll('\u0625', '\u0627')
        .replaceAll('\u0622', '\u0627')
        .replaceAll('\u0649', '\u064A')
        .replaceAll('\u0629', '\u0647');
    t = t.replaceAll(RegExp(r'[^0-9a-z\u0600-\u06FF]+'), ' ');
    return t.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  final k = norm(kicker);
  final t = norm(title);
  if (k.isEmpty || t.isEmpty) return false;
  if (k == t) return true;
  return t.startsWith(k) && (t.length == k.length || t[k.length] == ' ');
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(title!, style: theme.textTheme.titleMedium),
                    ),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 12),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// A number that matters, with its label under it.
class Figure extends StatelessWidget {
  const Figure({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.size = 26,
  });

  final String value;
  final String label;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    // A figure can carry a unit in either language, so the display face has to
    // follow the language and keep a fallback, or an Arabic unit draws as boxes.
    final arabic = AppScope.of(context).arabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppType.displayFamily(arabic),
            fontFamilyFallback: AppType.fallbackFor(arabic),
            fontSize: size,
            fontWeight: AppType.displayWeight(arabic),
            height: 1.1,
            color: color ?? p.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class FactRow extends StatelessWidget {
  const FactRow({super.key, required this.label, required this.value, this.onTap});
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(color: p.inkSoft),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(color: p.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum PillTone { neutral, primary, accent, quiet }

class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, this.tone = PillTone.neutral});
  final String text;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    final (bg, fg) = switch (tone) {
      PillTone.primary => (p.primarySoft, p.primary),
      PillTone.accent => (p.accentSoft, p.accent),
      PillTone.quiet => (p.cardDeep, p.inkSoft),
      PillTone.neutral => (p.cardDeep, p.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelMedium?.copyWith(color: fg, letterSpacing: 0.2),
      ),
    );
  }
}

/// The empty state every list uses, so "nothing here" never looks broken.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.icon,
    this.action,
  });
  final String title;
  final String body;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 12),
      child: Column(
        children: [
          if (icon != null) ...[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: p.primary),
            ),
            const SizedBox(height: 16),
          ],
          Text(title,
              style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(body,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center),
          ),
          if (action != null) ...[
            const SizedBox(height: 18),
            action!,
          ],
        ],
      ),
    );
  }
}

/// A thin progress line, used by the checklist and by the free-tier meter.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value, this.height = 8});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    final clamped = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Stack(
        children: [
          Container(height: height, color: p.cardDeep),
          FractionallySizedBox(
            widthFactor: clamped,
            child: Container(height: height, color: p.primary),
          ),
        ],
      ),
    );
  }
}


/// One line saying plainly that what is on screen is a worked example and not
/// the person's own records, with the action that clears it. One line because
/// the app's own first screen has to stay whole underneath it.
class ExampleNotice extends StatelessWidget {
  const ExampleNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 4, 2),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 15, color: p.accent),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              s.t('exampleTitle'),
              style: theme.textTheme.bodySmall?.copyWith(color: p.ink),
            ),
          ),
          TextButton(
            onPressed: c.clearExample,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(s.t('exampleClear')),
          ),
        ],
      ),
    );
  }
}

/// The space a floating action button takes at the bottom of a scrolling body:
/// the extended button's height plus its margin, twice over.
const double kFabInset = 88;

/// Wraps a scrolling body so its content stops above the floating action
/// button instead of running underneath it. A button drawn over a chart or over
/// the last line of a card hides the thing the card exists to show, and the
/// reader cannot tell whether the text ended or was cut. Reserving the band is
/// one change in the kit rather than a judgement per screen.
Widget fabSafeBody(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: kFabInset),
      child: child,
    );
