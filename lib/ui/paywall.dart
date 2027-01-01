import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart';
import '../core/ads/ad_slots.dart';
import '../core/billing.dart';
import '../core/theme.dart';
import '../data/store.dart';
import 'artwork.dart';

/// The paywall, and what happens after it is closed.
///
/// Two rules the sheet itself owns:
///
/// * Closed the first time, the person is shown the real discount offer
///   immediately - same unlock, lower price, packages read from the store. If
///   the store has no discount offering, nothing is shown: a price the store
///   does not have is not a discount, it is a fabricated number.
/// * Closed again, or bought, nothing else appears; closing the discount
///   returns to the first screen, not to the sheet behind it.
Future<void> showPaywall(BuildContext context, {bool atLimit = false}) async {
  final closed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PaywallSheet(atLimit: atLimit),
  );
  // A purchase pops with false; anything else - the button, the swipe, the back
  // gesture - is a close.
  if (closed == false) return;
  if (!context.mounted) return;

  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('paywall_closed_once') ?? false) return;
  await prefs.setBool('paywall_closed_once', true);

  final packages = await Billing.discountPackages();
  if (packages.isEmpty) {
    debugPrint('Paywall: no discount offering in the store, nothing to offer');
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => DiscountSheet(packages: packages),
  );
  if (!context.mounted) return;
  // Closing the discount goes home, not back to the paywall it came from.
  Navigator.of(context).popUntil((route) => route.isFirst);
}

class PaywallSheet extends StatefulWidget {
  const PaywallSheet({super.key, this.atLimit = false});

  /// True when the sheet was opened because the free limit was reached, which
  /// is where the rewarded option belongs: the person came here to keep adding
  /// records, and watching one ad is the free way to do it.
  final bool atLimit;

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
      Navigator.of(context).pop(false);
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
    if (ok) Navigator.of(context).pop(false);
  }

  /// Watch one ad for a few more free records. Only an earned reward grants
  /// anything: a dismissed or failed ad leaves the allowance where it was.
  Future<void> _watchAd() async {
    final c = AppScope.of(context);
    final s = c.strings;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final earned = await Ads.showRewarded();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!earned) {
      messenger.showSnackBar(
        SnackBar(content: Text(s.t('rewardedUnavailable'))),
      );
      return;
    }
    await c.grantAdBonus(AppController.adRewardRecords);
    if (!mounted) return;
    Navigator.of(context).pop(false);
    messenger.showSnackBar(SnackBar(content: Text(s.t('rewardedEarned'))));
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
        child: SingleChildScrollView(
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
            if (widget.atLimit)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _watchAd,
                  icon: const Icon(Icons.play_circle_outline, size: 20),
                  label: Text(s.t('rewardedOffer')),
                ),
              ),
            TextButton(
              onPressed: _busy ? null : _restore,
              child: Text(s.t('proRestore')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s.t('notNow')),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The real discount, once. Same product, lower price, read from the store; the
/// sheet has no price of its own.
class DiscountSheet extends StatelessWidget {
  const DiscountSheet({super.key, required this.packages});

  final List<Package> packages;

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
        child: SingleChildScrollView(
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
            const SizedBox(height: 18),
            Text(s.t('discountTitle'), style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(s.t('discountBody'), style: theme.textTheme.bodyLarge),
            const SizedBox(height: 18),
            for (final package in packages)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FilledButton(
                  onPressed: () async {
                    final ok = await Billing.purchase(package);
                    if (!context.mounted) return;
                    if (ok) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(s.t('proThanks'))));
                    }
                  },
                  child: Text(
                    '${package.storeProduct.title} · ${package.storeProduct.priceString}',
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.t('discountClose')),
            ),
            ],
          ),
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
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}
