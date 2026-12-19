import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/app.dart';
import 'package:renewalguard/core/l10n.dart';
import 'package:renewalguard/data/store.dart';

/// A screen that prints a string key instead of a sentence tells the user the
/// app is unfinished, and it happens in the language the author does not read:
/// homevault showed "itemsCount" on its Arabic room map, seven apps had no
/// due-date strings at all, and three seeds carried choice values that were not
/// options.
///
/// This opens the app in both languages and fails on any visible text that is
/// still a key: a name from either table, an identifier shape (camelCase or
/// dotted), or a raw choice option id. It is one test for all ten apps because
/// the screen tree is the engine's.
///
/// Every piece of text is remembered with the screen it was found on. The tabs
/// all build at once inside an IndexedStack, so "which tab was active" says
/// nothing about where a stray key came from; the page widget a Text sits in
/// does, and that is what a failure names.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final specStrings = (jsonDecode(File('assets/spec.json').readAsStringSync())
      as Map<String, dynamic>)['strings'] as Map<String, dynamic>?;

  Set<String> knownKeys() => {
        for (final code in ['en', 'ar']) ...{
          ...baseStrings[code]!.keys,
          ...?(specStrings?[code] as Map?)?.keys.map((k) => k.toString()),
        },
      };

  // Every sentence the tables can produce. A word that is a legitimate label -
  // "shared" is payer_shared's own English text - must never be mistaken for an
  // id, so an option id only counts as raw when it is not also a label.
  Set<String> knownValues() => {
        for (final code in ['en', 'ar']) ...{
          ...baseStrings[code]!.values,
          ...?(specStrings?[code] as Map?)?.values.map((v) => v.toString()),
        },
      };

  Set<String> optionIds() {
    final raw = jsonDecode(File('assets/spec.json').readAsStringSync()) as Map<String, dynamic>;
    final out = <String>{};
    for (final f in ((raw['fields'] as List?) ?? const []).cast<Map>()) {
      if (f['type'] != 'choice') continue;
      for (final o in (f['options'] as List?) ?? const []) {
        out.add((o is Map ? o['id'] : o).toString());
      }
    }
    return out;
  }

  final camel = RegExp(r'^[a-z]+([A-Z][a-zA-Z0-9]*)+$');
  final dotted = RegExp(r'^[a-zA-Z][a-zA-Z0-9]*(\.[a-zA-Z0-9]+)+$');

  /// The screen a piece of text belongs to: the nearest page widget above it.
  String screenOf(Element element) {
    var screen = 'app frame';
    element.visitAncestorElements((a) {
      final name = a.widget.runtimeType.toString();
      if (name.endsWith('Page')) {
        screen = name;
        return false;
      }
      return true;
    });
    return screen;
  }

  for (final language in ['en', 'ar']) {
    testWidgets('no screen prints a key instead of a sentence ($language)',
        (tester) async {
      SharedPreferences.setMockInitialValues({'language': language});
      final controller = await AppController.load();
      await tester.pumpWidget(RoidApp(controller: controller));
      await tester.pump(const Duration(milliseconds: 600));

      // Text -> the screens it was seen on. Offstage widgets count: every tab
      // is built at once, and a key on a tab nobody tapped is still shipped.
      final seen = <String, Set<String>>{};
      for (final element in find.byType(Text, skipOffstage: false).evaluate()) {
        final data = (element.widget as Text).data;
        if (data == null) continue;
        final text = data.trim();
        if (text.isEmpty) continue;
        (seen[text] ??= <String>{}).add(screenOf(element));
      }

      expect(seen, isNotEmpty, reason: 'no text was found on any screen');
      final keys = knownKeys();
      final values = knownValues();
      final options = optionIds();
      bool isKey(String t) =>
          keys.contains(t) ||
          (options.contains(t) && !values.contains(t)) ||
          camel.hasMatch(t) ||
          dotted.hasMatch(t);
      String whereSeen(String t) => (seen[t]!.toList()..sort()).join(', ');

      // Which widget rendered it, which screen it was on, and what it sits in:
      // a bare key on screen is only half the report, the other half is the
      // screen and the widget to fix.
      final where = <String>[];
      for (final t in seen.keys.where(isKey)) {
        for (final element in find.text(t, skipOffstage: false).evaluate()) {
          final chain = <String>[];
          element.visitAncestorElements((a) {
            final name = a.widget.runtimeType.toString();
            if (!chain.contains(name)) chain.add(name);
            return chain.length < 14;
          });
          String origin = '';
          try {
            // Where the widget was written, when the debug build kept it.
            origin = element.renderObject?.debugCreator?.toString() ?? '';
          } catch (_) {}
          where.add('"$t" on ${screenOf(element)} inside ${chain.join(' < ')} '
              '(${element.widget.runtimeType})${origin.isEmpty ? '' : '\n      origin: $origin'}');
        }
      }
      final raw = (seen.keys.where(isKey).toList()..sort())
          .map((t) => '$t (on ${whereSeen(t)})')
          .toList();
      expect(raw, isEmpty,
          reason: '$language shows the key itself on screen: $raw\n'
              'rendered by:\n  ${where.join('\n  ')}\n'
              'all visible text: ${(seen.keys.toList()..sort())}');
      expect(tester.takeException(), isNull);

      // Take the tree down before the test ends, so the ad and store futures the
      // first frame started are not left holding the isolate open. No timed
      // pump here: a timer that reschedules itself would spin forever.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}
