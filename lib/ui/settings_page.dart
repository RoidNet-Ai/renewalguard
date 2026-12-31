import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../core/config/app_config.dart';
import '../core/billing.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../report/export.dart';
import 'paywall.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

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
        PageHeader(kicker: s.t('tabSettings'), title: s.t('tabSettings')),
        const SizedBox(height: 16),
        SectionCard(
          title: s.t('language'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in [
                ('system', s.t('languageSystem')),
                ('en', 'English'),
                ('ar', 'العربية'),
              ])
                ChoiceChip(
                  label: Text(entry.$2),
                  selected: c.language == entry.$1,
                  onSelected: (_) => c.setLanguage(entry.$1),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('currency'),
          child: DropdownButtonFormField<String>(
            initialValue: c.currency,
            // A currency code is short, but the field has to hold the widest
            // one at a raised text scale without pushing the chevron off the
            // row, so it expands instead of sizing to its longest item.
            isExpanded: true,
            items: [
              for (final code in currencyList)
                DropdownMenuItem(value: code, child: Text(code)),
            ],
            onChanged: (value) => c.setCurrency(value ?? 'USD'),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('dataTitle'),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final file = await buildCsvReport(c, c.records);
                        if (file == null) return;
                        await shareFile(file, subject: c.spec.name(arabic));
                      },
                      child: Text(s.t('exportCsv')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final file = await buildPdfReport(c, c.records);
                        if (file == null) return;
                        await shareFile(file, subject: c.spec.name(arabic));
                      },
                      child: Text(s.t('exportPdf')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final file = await buildBackupFile(c);
                  if (file == null) return;
                  await shareFile(file, subject: c.spec.name(arabic));
                },
                icon: const Icon(Icons.save_alt, size: 20),
                label: Text(s.t('backup')),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _restore(context, c),
                icon: const Icon(Icons.restore, size: 20),
                label: Text(s.t('restore')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('proTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Billing.isPro.value ? s.t('proActive') : s.t('proBody'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: Billing.isPro.value
                    ? null
                    : () => showPaywall(context),
                child: Text(
                  Billing.isPro.value ? s.t('proActive') : s.t('unlockPro'),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Billing.restore();
                },
                child: Text(s.t('restorePurchases')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('rateApp'),
          child: OutlinedButton.icon(
            onPressed: () async {
              final review = InAppReview.instance;
              try {
                if (await review.isAvailable()) {
                  await review.requestReview();
                  return;
                }
              } catch (_) {}
              await review.openStoreListing(
                appStoreId: '',
              );
            },
            icon: const Icon(Icons.star_outline, size: 20),
            label: Text(s.t('rateApp')),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('contactTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Contact follows the market, not the developer's habit: the
              // Arabic screen opens a WhatsApp chat, the English one writes an
              // email. Neither prints a phone number.
              if (arabic)
                OutlinedButton.icon(
                  onPressed: () => _open(AppConfig.getWhatsappUrl('ar')),
                  icon: const Icon(Icons.chat_outlined, size: 20),
                  label: Text(s.t('contactWhatsapp')),
                )
              else
                FilledButton.icon(
                  onPressed: () => _open(AppConfig.getSupportEmailUrl()),
                  icon: const Icon(Icons.mail_outline, size: 20),
                  label: Text(s.t('contactEmail')),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('privacyTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('privacyBody'),
                style: theme.textTheme.bodyMedium?.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => _open(AppConfig.privacyPolicyUrl),
                    child: Text(s.t('openPrivacy')),
                  ),
                  TextButton(
                    onPressed: () => _open(AppConfig.termsOfUseUrl),
                    child: Text(s.t('openTerms')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('aboutTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FactRow(label: s.t('version'), value: '1.0.0'),
              FactRow(label: 'Package', value: c.spec.package),
              // RoidNet belongs here and nowhere else in the app: the store
              // name and this line, with the site behind it.
              FactRow(
                label: s.t('developerLabel'),
                value: AppConfig.developerName,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _open(AppConfig.roidnetUrl),
                  icon: const Icon(Icons.public, size: 18),
                  label: Text(s.t('websiteLabel')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Opening a link never throws into a build: a phone with no browser, or a
  /// tap that arrives after the page is gone, is not an error the person sees.
  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Silent on purpose: nothing on this screen depends on the browser.
    }
  }

  Future<void> _restore(BuildContext context, AppController c) async {
    final s = c.strings;
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('restore')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.t('restoreHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(controller: controller, maxLines: 4),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(s.t('restore')),
          ),
        ],
      ),
    );
    if (raw == null || raw.trim().isEmpty) return;
    final ok = await c.restoreJson(raw);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? s.t('restoreDone') : s.t('restoreFailed'))),
    );
  }
}

Future<File?> buildBackupFile(AppController c) async {
  try {
    final file = await backupFile(c);
    return file;
  } catch (_) {
    return null;
  }
}
