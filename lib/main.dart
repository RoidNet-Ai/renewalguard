import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/ads/ad_slots.dart';
import 'core/reminders.dart';
import 'core/ads/ads_init.dart';
import 'core/billing.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await AppController.load();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    RoidApp(
      controller: controller,
      showIntro: !(prefs.getBool('intro_seen') ?? false),
    ),
  );

  // Neither may delay the first frame: every app works offline, with no
  // account, whether or not consent or the store answers.
  unawaited(Reminders.init());
  unawaited(Billing.start());
  unawaited(AdsInit.start());
  // The app open ad is loaded now and shown on the next return from the
  // background, never on this first frame.
  unawaited(Ads.preloadAppOpen());
}
