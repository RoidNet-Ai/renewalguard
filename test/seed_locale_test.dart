import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// A seed written per locale can be wrong in ways that look finished: a locale
/// that is really the English row with two words changed, a row missing a
/// field, a figure that is a formatted string instead of a number, or Arabic
/// prose with an English label left in it.
///
/// The English example is the reference. Every locale must have the same shape,
/// must carry the same figures and flags, and must actually say something
/// different - a translation that did not happen is the defect this exists for.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> spec;
  late List<dynamic> example;
  late Map<String, dynamic> byLocale;

  setUpAll(() async {
    spec = jsonDecode(await rootBundle.loadString('assets/spec.json')) as Map<String, dynamic>;
    example = (spec['example'] as List?) ?? const [];
    byLocale = (spec['exampleI18n'] as Map?)?.cast<String, dynamic>() ?? const {};
  });

  List<String> textValues(Map row, {Set<String>? only}) => [
        for (final e in row.entries)
          if (e.value is String &&
              e.value.toString().isNotEmpty &&
              (only == null || only.contains(e.key)))
            e.value as String,
      ];

  // The fields a person writes prose in. Choice fields hold option ids
  // ("identity", "insurance"), which are data, not copy, and are the same in
  // every language by design.
  Set<String> proseFields() => {
        for (final f in ((spec['fields'] as List?) ?? const []).cast<Map>())
          if (f['type'] == 'text' || f['type'] == 'note') f['id'] as String,
      };

  test('every locale has the same rows, fields and figures as the example', () {
    if (byLocale.isEmpty) return;
    expect(example, isNotEmpty, reason: 'a localized seed needs an English example');

    for (final locale in byLocale.keys) {
      final rows = byLocale[locale] as List;
      expect(rows.length, example.length,
          reason: '$locale has ${rows.length} rows and the example has ${example.length}');
      for (var i = 0; i < rows.length; i++) {
        final localized = (rows[i] as Map).cast<String, dynamic>();
        final plain = (example[i] as Map).cast<String, dynamic>();
        expect(localized.keys.toSet(), plain.keys.toSet(),
            reason: '$locale row $i has different fields than the example');
        for (final key in plain.keys) {
          final a = plain[key];
          final b = localized[key];
          if (a is num || a is bool || a == null) {
            expect(b, a, reason: '$locale row $i field $key must keep the example figure');
          }
        }
      }
    }
  });

  test('the English locale is the example, not a second copy of it', () {
    if (byLocale['en'] == null) return;
    expect(byLocale['en'], example,
        reason: 'exampleI18n.en and example are the same records or one is stale');
  });

  test('each locale actually says something different, field by field', () {
    if (byLocale.isEmpty) return;
    final prose = proseFields();
    for (final locale in byLocale.keys) {
      if (locale == 'en') continue;
      final rows = (byLocale[locale] as List).cast<Map>();
      for (var i = 0; i < example.length; i++) {
        final plain = (example[i] as Map).cast<String, dynamic>();
        final localized = rows[i];
        for (final field in prose) {
          final english = plain[field];
          if (english is! String || english.trim().isEmpty) continue;
          // A code, a barcode or a serial carries no prose and is the same in
          // every language; anything declared as a name is the same too.
          final hasLetters = RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(english);
          final allowed = ((spec['seedLatinOk'] as List?) ?? const []).cast<String>();
          if (!hasLetters || allowed.contains(english)) continue;
          final translated = localized[field];
          expect(translated, isA<String>(), reason: '$locale row $i lost $field');
          expect(translated, isNot(english),
              reason: '$locale row $i field $field is still the English text: "$english"');
        }
      }
    }
  });

  test('Arabic rows carry no English left in them', () {
    final rows = byLocale['ar'];
    if (rows == null) return;
    // Names, codes and labels that are not words (a box code, a serial, a pet's
    // name) are declared by the app in seedLatinOk; everything else in an
    // Arabic row is Arabic.
    final allowed = ((spec['seedLatinOk'] as List?) ?? const []).cast<String>();
    final latinRun = RegExp(r'[A-Za-z]{3,}');
    final prose = proseFields();
    for (final row in (rows as List).cast<Map>()) {
      for (final value in textValues(row, only: prose)) {
        final match = latinRun.firstMatch(value);
        if (match == null) continue;
        final token = match.group(0)!;
        expect(allowed.contains(token) || allowed.contains(value), isTrue,
            reason: 'Arabic seed row has English in it: "$value" (word: $token)');
      }
    }
  });

  test('every choice value is an option the field actually offers', () {
    if (example.isEmpty) return;
    final options = <String, List<String>>{
      for (final f in ((spec['fields'] as List?) ?? const []).cast<Map>())
        if (f['type'] == 'choice')
          f['id'] as String: [
            for (final o in (f['options'] as List?) ?? const [])
              (o is Map ? o['id'] : o).toString(),
          ],
    };
    for (final locale in ['', ...byLocale.keys]) {
      final rows = (locale.isEmpty ? example : byLocale[locale] as List).cast<Map>();
      for (var i = 0; i < rows.length; i++) {
        for (final entry in options.entries) {
          final value = rows[i][entry.key];
          if (value == null || value == '') continue;
          expect(entry.value, contains(value),
              reason: '${locale.isEmpty ? 'example' : locale} row $i sets '
                  '${entry.key} to "$value", which is not one of ${entry.value}');
        }
      }
    }
  });

  test('figures are numbers, not formatted money', () {
    if (example.isEmpty) return;
    final formatted = RegExp(r'[$€£₺]|\d[,\u00A0\u202F]\d{3}');
    for (final locale in ['', ...byLocale.keys]) {
      final rows = (locale.isEmpty ? example : byLocale[locale] as List).cast<Map>();
      for (final row in rows) {
        for (final value in textValues(row)) {
          expect(formatted.hasMatch(value), isFalse,
              reason: '${locale.isEmpty ? 'example' : locale} holds formatted money in a '
                  'text field: "$value" - the app formats amounts itself');
        }
      }
    }
  });
}
