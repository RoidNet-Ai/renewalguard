import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../app.dart';
import '../core/billing.dart';
import '../core/theme.dart';
import 'artwork.dart';

Future<void> showPaywall(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const PaywallSheet(),
  );
}

class PaywallSheet extends StatefulWidget {
  const PaywallSheet({super.key});

  @override
  State<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends State<PaywallSheet> {
  List<Package> _packages = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final packages = await Billing.packages();
    if (!mounted) return;
    setState(() {
      _packages = packages;
      _loading = false;
    });
  }

  Future<void> _buy(Package package) async {
    setState(() => _busy = true);
    final ok = await Billing.purchase(package);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppScope.of(context).strings.t('proThanks'))),
      );
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    final ok = await Billing.restore();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);

    return Container(
      decoration: BoxDecoration(
        color: p.paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: p.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            HeroArt(motif: c.spec.motif, height: 120),
            const SizedBox(height: 18),
            Text(s.t('proTitle'), style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(s.t('proBody'), style: theme.textTheme.bodyLarge),
            const SizedBox(height: 14),
            _Benefit(text: s.t('proBenefit1')),
            _Benefit(text: s.t('proBenefit2')),
            _Benefit(text: s.t('proBenefit3')),
            const SizedBox(height: 18),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_packages.isEmpty)
              Text(
                s.t('proUnavailable'),
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              )
            else
              for (final package in _packages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton(
                    onPressed: _busy ? null : () => _buy(package),
                    child: Text(
                      '${package.storeProduct.title} · ${package.storeProduct.priceString}',
                    ),
                  ),
                ),
            TextButton(
              onPressed: _busy ? null : _restore,
              child: Text(s.t('proRestore')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.t('notNow')),
            ),
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(AppScope.of(context).spec, theme.brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle, size: 20, color: p.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
