import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/l10n.dart';

/// A screen asks for a string by key. If the key is missing from a language's
/// table, the app prints the key itself: homevault shipped a card labelled
/// "itemsCount" in Arabic because the code asked for the singular/plural key
/// through t() instead of tn(), and nothing failed.
///
/// This reads the app's own sources: the two string tables must hold the same
/// keys, and every key a screen names must exist in both.
void main() {
  // The engine's table plus the app's own keys: an app adds strings of its own
  // (its signature screen), and those live in its spec, not in the kit.
  final specStrings = (jsonDecode(File('assets/spec.json').readAsStringSync())
      as Map<String, dynamic>)['strings'] as Map<String, dynamic>?;
  final tables = {
    for (final code in ['en', 'ar'])
      code: {
        ...baseStrings[code]!.keys,
        ...?(specStrings?[code] as Map?)?.keys.map((k) => k.toString()),
      },
  };

  test('both languages hold the same keys', () {
    final t = tables;
    expect(t['en']!.length, greaterThan(100), reason: 'the tables did not load');
    final missingInAr = t['en']!.difference(t['ar']!);
    final missingInEn = t['ar']!.difference(t['en']!);
    expect(missingInAr, isEmpty, reason: 'keys with no Arabic: $missingInAr');
    expect(missingInEn, isEmpty, reason: 'keys with no English: $missingInEn');
  });

  test('every counted noun has the branches its language asks for', () {
    // tn() picks the branch from the count: English asks for .one or .many,
    // Arabic for .one, .two, .few or .many. A base missing one of its own
    // branches prints the key, so each language must carry exactly the set it
    // will ask for.
    final needed = {'en': ['one', 'many'], 'ar': ['one', 'two', 'few', 'many']};
    for (final entry in needed.entries) {
      final code = entry.key;
      final keys = tables[code]!;
      final bases = {
        for (final k in keys)
          if (k.endsWith('.one')) k.substring(0, k.length - 4),
      };
      expect(bases, isNotEmpty, reason: 'no counted nouns found in $code');
      for (final base in bases) {
        for (final form in entry.value) {
          expect(keys.contains('$base.$form'), isTrue,
              reason: '$code has $base.one but no $base.$form, which tn() asks for');
        }
      }
    }
  });

  test('every key a screen asks for exists in both languages', () {
    final t = tables;
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);

    final missing = <String>[];
    // t('key') or tn('key'): the count forms of a tn key are key.one/.two/...
    final call = RegExp(r"\.t(n)?\(\s*'([A-Za-z][A-Za-z0-9_.]*)'");
    for (final file in files) {
      final text = file.readAsStringSync();
      for (final m in call.allMatches(text)) {
        final plural = m.group(1) == 'n';
        final key = m.group(2)!;
        final name = plural ? '$key.one' : key;
        final inEn = t['en']!.contains(name);
        final inAr = t['ar']!.contains(name);
        if (!inEn || !inAr) {
          missing.add("${file.path}: ${plural ? 'tn' : 't'}('$key') "
              '${inEn ? 'has no Arabic' : 'has no English'}');
        }
      }
    }
    expect(missing, isEmpty,
        reason: 'these calls would print the key itself on screen: $missing');
  });
}
