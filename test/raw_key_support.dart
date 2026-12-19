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
/// This walks every tab in one language and fails on any visible text that is
/// still a key: a name from either table, an identifier shape (camelCase or
/// dotted), or a raw choice option id. It is one test for all ten apps because
/// the screen tree is the engine's.
///
/// Every piece of text is remembered with the tabs it was on, so a failure says
/// which screen to open instead of leaving the next person to walk the app
/// looking for it.
void rawKeyWalk(String language) {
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

  testWidgets('no screen prints a key instead of a sentence ($language)',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': language});
    final controller = await AppController.load();
    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 600));

    // Text -> the screens it was seen on. The first screen is whatever the
    // app opens on, before any tab is tapped.
    final seen = <String, Set<String>>{};
    var tab = 'opening screen';
    void collect() {
      for (final w in tester.allWidgets) {
        if (w.runtimeType.toString() != 'Text') continue;
        final data = (w as dynamic).data as String?;
        if (data == null) continue;
        final text = data.trim();
        if (text.isEmpty) continue;
        (seen[text] ??= <String>{}).add(tab);
      }
    }

    collect();
    for (final key in controller.spec.nav) {
      final label = controller.strings.t(key);
      final finder = find.text(label);
      if (finder.evaluate().isEmpty) continue;
      await tester.tap(finder.first);
      await tester.pump(const Duration(milliseconds: 400));
      // The tab's own id and the words on its button: the id is what a fix
      // greps for, the words are what the reader sees.
      tab = key == label ? key : '$key ("$label")';
      collect();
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
        where.add('"$t" on ${whereSeen(t)} inside ${chain.join(' < ')} '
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

    // Leave nothing running behind the test. The app starts its ad and store
    // timers on the first frame, and an isolate that never goes quiet makes
    // the harness report the next file as broken instead of this one.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
