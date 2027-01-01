import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/ads/ad_slots.dart';
import 'core/ads/banner_ad_bar.dart';
import 'core/back_guard.dart';
import 'core/theme.dart';
import 'data/store.dart';
import 'ui/extra_page.dart';
import 'ui/intro.dart';
import 'ui/library_page.dart';
import 'ui/paywall.dart';
import 'ui/records_page.dart';
import 'ui/settings_page.dart';
import 'ui/signature_page.dart';
import 'ui/tools_page.dart';
import 'ui/widgets.dart';

/// The controller is reachable from every screen and rebuilds its subtree
/// when a record, a setting or a checklist answer changes.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!.notifier!;
  }
}

class RoidApp extends StatefulWidget {
  const RoidApp({super.key, required this.controller, this.showIntro = false});
  final AppController controller;
  final bool showIntro;

  @override
  State<RoidApp> createState() => _RoidAppState();
}

class _RoidAppState extends State<RoidApp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  bool _resumed = true;
  late bool _intro = widget.showIntro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed != _resumed) setState(() => _resumed = resumed);
    // Coming back from the background is the one moment the app open ad is
    // allowed: the first frame of a cold start is the person's own screen.
    if (resumed) unawaited(Ads.onResume());
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AppScope(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final language = controller.language;
          final chosen = language == 'system' ? null : Locale(language);
          final arabic = language == 'ar';
          return TickerMode(
            enabled: _resumed,
            child: MaterialApp(
              navigatorKey: _navigatorKey,
              title: controller.spec.nameEn,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(
                controller.spec,
                Brightness.light,
                arabic: arabic,
              ),
              darkTheme: AppTheme.build(
                controller.spec,
                Brightness.dark,
                arabic: arabic,
              ),
              locale: chosen,
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              // Above the Navigator, so no screen that can show example
              // figures can be reached without the marker on it.
              builder: (context, child) {
                final c = AppScope.of(context);
                return ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Column(
                    children: [
                      if (c.exampleActive)
                        SafeArea(bottom: false, child: const ExampleNotice()),
                      Expanded(child: child ?? const SizedBox.shrink()),
                    ],
                  ),
                );
              },
              home: _intro
                  ? IntroPages(
                      onDone: () {
                        setState(() => _intro = false);
                        unawaited(_rememberIntroSeen());
                        // The paywall appears once, right after the first-run
                        // steps: the person has just seen what the app does and
                        // what the free tier holds, which is the honest moment to
                        // say what the unlock costs. Closing it shows the real
                        // discount once; showPaywall owns that rule.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          final navContext = _navigatorKey.currentContext;
                          if (navContext != null) {
                            unawaited(_showPaywallAfterIntro(navContext));
                          }
                        });
                      },
                    )
                  : const RootShell(),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _rememberIntroSeen() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('intro_seen', true);
}

/// The one paywall that follows the first-run steps, and only once: the flag is
/// written before the sheet opens, so a person who kills the app on the sheet
/// does not meet it again on the next launch.
Future<void> _showPaywallAfterIntro(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('paywall_after_intro') ?? false) return;
  await prefs.setBool('paywall_after_intro', true);
  if (!context.mounted) return;
  await showPaywall(context);
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  static const Map<String, Widget> _pages = {
    'records': RecordsPage(),
    'library': LibraryPage(),
    'tools': ToolsPage(),
    'settings': SettingsPage(),
    'signature': SignaturePage(),
    'extra': ExtraPage(),
  };

  static IconData _icon(String id, String signatureIcon, bool selected) {
    switch (id) {
      case 'home':
        return selected
            ? Icons.space_dashboard
            : Icons.space_dashboard_outlined;
      case 'records':
        return selected ? Icons.list_alt : Icons.list_alt_outlined;
      case 'library':
        return selected ? Icons.menu_book : Icons.menu_book_outlined;
      case 'tools':
        return selected ? Icons.calculate : Icons.calculate_outlined;
      case 'settings':
        return selected ? Icons.tune : Icons.tune_outlined;
      case 'extra':
        return selected ? Icons.insights : Icons.insights_outlined;
      default:
        switch (signatureIcon) {
          case 'grid':
            return selected ? Icons.grid_on : Icons.grid_on_outlined;
          case 'timeline':
            return selected ? Icons.timeline : Icons.timeline_outlined;
          case 'chart':
            return selected ? Icons.show_chart : Icons.show_chart_outlined;
          case 'calendar':
            return selected
                ? Icons.calendar_month
                : Icons.calendar_month_outlined;
          case 'map':
            return selected ? Icons.map : Icons.map_outlined;
          case 'sheet':
            return selected ? Icons.description : Icons.description_outlined;
          case 'envelope':
            return selected
                ? Icons.account_balance_wallet
                : Icons.account_balance_wallet_outlined;
          case 'wall':
            return selected ? Icons.view_module : Icons.view_module_outlined;
          case 'pipeline':
            return selected ? Icons.account_tree : Icons.account_tree_outlined;
          default:
            return selected ? Icons.star : Icons.star_outline;
        }
    }
  }

  static String _label(String id, dynamic s) {
    switch (id) {
      case 'home':
        return s.t('tabHome');
      case 'records':
        return s.t('tabRecords');
      case 'library':
        return s.t('tabLibrary');
      case 'tools':
        return s.t('tabTools');
      case 'settings':
        return s.t('tabSettings');
      case 'extra':
        return s.t('tabExtra');
      default:
        return s.t('tabSignature');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final nav = c.spec.nav.isEmpty
        ? const ['signature', 'records', 'library', 'tools', 'settings']
        : c.spec.nav;
    if (_index >= nav.length) _index = 0;
    return BackGuard(
      atHome: _index == 0,
      onLeaveTab: () => setState(() => _index = 0),
      hint: s.t('backExitHint'),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: [
                    for (final id in nav)
                      _pages[id] ??
                          _pages[nav.first] ??
                          const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BannerAdBar(),
            NavigationBar(
              height: 64,
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
            for (final id in nav)
              NavigationDestination(
                icon: Icon(_icon(id, c.spec.signatureIcon, false)),
                selectedIcon: Icon(_icon(id, c.spec.signatureIcon, true)),
                label: _label(id, s),
              ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
