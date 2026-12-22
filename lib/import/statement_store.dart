/// What the import remembers between statements: the column mapping for each
/// bank, the merchants the person said are not subscriptions, the records an
/// import already created, and any relabelling.
///
/// All of it is additive. Nothing here reads or writes the app's own record
/// list, so a person with subscriptions typed by hand keeps every one of them.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'detect.dart';
import 'statement.dart';

class StatementStore {
  StatementStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<StatementStore> open() async =>
      StatementStore(await SharedPreferences.getInstance());

  static const String mapsKey = 'statement_maps';
  static const String dismissedKey = 'statement_dismissed';
  static const String linksKey = 'statement_links';
  static const String kindsKey = 'statement_kinds';

  Map<String, dynamic> _map(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final data = jsonDecode(raw);
      return data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
    } catch (_) {
      // A store that cannot be read is an empty one; the app still opens.
      return <String, dynamic>{};
    }
  }

  Future<void> _write(String key, Map<String, dynamic> value) =>
      _prefs.setString(key, jsonEncode(value));

  /// The mapping the person confirmed for this bank's file, if they have.
  StatementMapping? mappingFor(String bankKey) {
    final raw = _map(mapsKey)[bankKey];
    if (raw is! Map) return null;
    return StatementMapping.fromJson(raw.cast<String, dynamic>());
  }

  Future<void> saveMapping(StatementMapping mapping) async {
    if (mapping.bankKey.isEmpty) return;
    final all = _map(mapsKey)..[mapping.bankKey] = mapping.toJson();
    await _write(mapsKey, all);
  }

  /// Merchants the person has told the app are not subscriptions. A dismissal
  /// is keyed by the cleaned name, so it survives a price rise, a new reference
  /// number and the next statement.
  Set<String> dismissed() => _map(dismissedKey).keys.toSet();

  Future<void> dismiss(String key) async {
    final all = _map(dismissedKey)..[key] = true;
    await _write(dismissedKey, all);
  }

  Future<void> restore(String key) async {
    final all = _map(dismissedKey)..remove(key);
    await _write(dismissedKey, all);
  }

  /// Merchant name -> the record an earlier import made for it, so a second
  /// statement does not add the same subscription twice.
  Map<String, String> links() =>
      _map(linksKey).map((k, v) => MapEntry(k, '$v'));

  Future<void> link(String key, String recordId) async {
    final all = _map(linksKey)..[key] = recordId;
    await _write(linksKey, all);
  }

  /// Merchant name -> the label the person chose, when they changed it.
  Map<String, SeriesKind> kinds() {
    final out = <String, SeriesKind>{};
    _map(kindsKey).forEach((key, value) {
      for (final kind in SeriesKind.values) {
        if (kind.name == value) out[key] = kind;
      }
    });
    return out;
  }

  Future<void> setKind(String key, SeriesKind kind) async {
    final all = _map(kindsKey)..[key] = kind.name;
    await _write(kindsKey, all);
  }
}
