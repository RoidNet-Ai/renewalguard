/// What the statement reader remembers between imports: the columns a person
/// confirmed for a bank, and the charges they said are not charges.
///
/// Both live on the phone with everything else. A confirmed mapping turns the
/// exact layout of a bank's export into a problem solved once - the next import
/// of the same bank needs no decision - and a dismissal is remembered by the
/// charge's own identity, so it survives the next import even after a price
/// change.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'statement.dart';

class StatementMemory {
  StatementMemory(this._prefs);

  final SharedPreferences _prefs;

  static const String _mappingPrefix = 'statementMapping.';
  static const String _dismissedKey = 'statementDismissed';
  static const String _confirmedKey = 'statementConfirmedRenewals';

  /// The mapping confirmed for this bank, or null when it has not been read
  /// before.
  ColumnMapping? mappingFor(String formatId) {
    final raw = _prefs.getString('$_mappingPrefix$formatId');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return ColumnMapping.fromJson(decoded);
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> rememberMapping(String formatId, ColumnMapping mapping) =>
      _prefs.setString('$_mappingPrefix$formatId', jsonEncode(mapping.toJson()));

  Set<String> get dismissed =>
      (_prefs.getStringList(_dismissedKey) ?? const <String>[]).toSet();

  Future<void> dismiss(String id) async {
    final next = dismissed..add(id);
    await _prefs.setStringList(_dismissedKey, next.toList());
  }

  Future<void> restore(String id) async {
    final next = dismissed..remove(id);
    await _prefs.setStringList(_dismissedKey, next.toList());
  }

  /// Renewals the person said are the same subscription, so the next import
  /// shows them as one annual charge with a price history instead of asking
  /// again.
  Set<String> get confirmedRenewals =>
      (_prefs.getStringList(_confirmedKey) ?? const <String>[]).toSet();

  Future<void> confirmRenewal(String id) async {
    final next = confirmedRenewals..add(id);
    await _prefs.setStringList(_confirmedKey, next.toList());
  }

  Future<void> forgetRenewal(String id) async {
    final next = confirmedRenewals..remove(id);
    await _prefs.setStringList(_confirmedKey, next.toList());
  }
}
