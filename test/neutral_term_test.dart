import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The other parent has one name in Arabic: الطرف الآخر. Not الوالد, which
/// names a father and picks a side in a record either parent can keep, and not
/// a bare masculine pronoun agreeing with the English instead of with the noun.
///
/// This is a gate over the whole string table, not a pass over the two lines
/// that were wrong once. It reads the app's own assets, so a line added next
/// month that reaches for والد, or writes "دفعه هو", fails here rather than on
/// a store page.
///
/// The term itself is read from the spec (constants.otherPartyAr) and never
/// repeated in this file, so the copy and the test cannot drift apart. An app
/// whose model has no other party declares no constant and skips.
void main() {
  final spec =
      jsonDecode(File('assets/spec.json').readAsStringSync()) as Map<String, dynamic>;
  final content =
      jsonDecode(File('assets/content.json').readAsStringSync()) as Map<String, dynamic>;
  final constants =
      (spec['constants'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
  final other = constants['otherPartyAr'] as String?;

  // path -> string, per language. The language slot in a path is the same for
  // both maps, so the English side of an Arabic string is en[path].
  final ar = <String, String>{};
  final en = <String, String>{};

  void walk(Object? node, String path, String? lang) {
    if (node is Map) {
      node.forEach((k, v) {
        final key = k.toString();
        if (key == 'ar' || key.endsWith('Ar')) {
          // The key keeps its name and loses only the language suffix, so
          // nameAr/taglineAr/descriptionAr cannot collapse onto one path and
          // quietly overwrite each other in the table below.
          walk(v, '$path.${key.substring(0, key.length - 2)}@', 'ar');
        } else if (key == 'en' || key.endsWith('En')) {
          walk(v, '$path.${key.substring(0, key.length - 2)}@', 'en');
        } else {
          walk(v, '$path.$key', lang);
        }
      });
    } else if (node is List) {
      for (var i = 0; i < node.length; i++) {
        walk(node[i], '$path[$i]', lang);
      }
    } else if (node is String && lang != null) {
      (lang == 'ar' ? ar : en)[path] = node;
    }
  }

  walk(spec, 'spec', null);
  walk(content, 'content', null);

  // A word, not a substring: "والدواء" and "والدروس" are و plus a noun and must
  // not trip this, so the string is split into Arabic words first and only a
  // whole word counts, with the article and a preposition peeled off.
  const fatherForms = {
    'والد', 'والدة', 'والده', 'والدها', 'والدهم', 'والدك', 'والدكم', 'والدته',
    'والدتك', 'والدين', 'والدان',
  };
  bool namesFather(String value) {
    for (final token in value.split(RegExp(r'[^\u0600-\u06FF]+'))) {
      if (token.isEmpty) continue;
      var t = token.startsWith('ال') ? token.substring(2) : token;
      if (fatherForms.contains(t)) return true;
      if (t.length > 1 && 'وفبلك'.contains(t[0]) && fatherForms.contains(t.substring(1))) {
        return true;
      }
    }
    return false;
  }

  test('Arabic copy never names a parent as والد', () {
    if (other == null || other.isEmpty) return;
    expect(ar, isNotEmpty, reason: 'no Arabic strings found in the assets');
    expect(ar.values.where((v) => v.contains('طرف')).length, greaterThanOrEqualTo(3),
        reason: 'the Arabic table looks wrong: too few strings name a طرف at all');

    for (final e in ar.entries) {
      expect(namesFather(e.value), isFalse,
          reason: '${e.key} names a parent as والد: "${e.value}"');
    }
  });

  test('the neutral term has one spelling', () {
    if (other == null || other.isEmpty) return;
    for (final e in ar.entries) {
      expect(
          e.value.contains('الطرف الاخر') || e.value.contains('الطرف الأخر'), isFalse,
          reason: '${e.key} spells the term without its hamza: "${e.value}"');
    }
  });

  test('every string that names the other parent uses the neutral term', () {
    if (other == null || other.isEmpty) return;
    // The English side is the concept detector: wherever English says the other
    // parent is the actor, the Arabic has to name them the neutral way.
    final names = RegExp(r'other parent|the other\b|other party|paid by them|they paid',
        caseSensitive: false);
    final required = <String>[];
    for (final path in ar.keys) {
      final english = en[path];
      if (english == null || !names.hasMatch(english)) continue;
      required.add(path);
      expect(ar[path]!.contains(other), isTrue,
          reason: '$path names the other parent in English ("$english") but its '
              'Arabic does not say "$other": "${ar[path]}"');
    }
    expect(required.length, greaterThanOrEqualTo(6),
        reason: 'the English wording moved and this rule lost its coverage: it '
            'now matches only ${required.length} strings');
  });

  test('no payment or share verb hands the other parent a masculine pronoun', () {
    if (other == null || other.isEmpty) return;
    // \b is an ASCII word boundary and Arabic letters are not word
    // characters to it, so the boundary is written out: the pronoun ends where
    // the next character is not an Arabic letter.
    final pronoun =
        RegExp(r'(دفعه|دفعته|دفع|حصته|حصة|سجله|سجلته|أرسله|أرسلته)\s+هو(?![؀-ۿ])');
    for (final e in ar.entries) {
      expect(pronoun.hasMatch(e.value), isFalse,
          reason: '${e.key} gives the other parent "هو": "${e.value}"');
    }
  });
}
