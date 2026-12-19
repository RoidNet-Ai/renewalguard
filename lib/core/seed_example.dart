/// The app's worked example, in the phone's language.
///
/// The example is the only thing a new user sees, so an English example on an
/// Arabic phone breaks the one promise that screen makes: this is what yours
/// will look like. The prose lives per locale in the spec under `exampleI18n`,
/// keyed like the strings table; `example` stays as the English fallback so an
/// app without translations still starts.
List<Map<String, dynamic>> seedExampleFor(
  Map<String, dynamic> specJson,
  String language,
) {
  final byLocale = specJson['exampleI18n'];
  if (byLocale is Map) {
    final exact = byLocale[language];
    if (exact is List && exact.isNotEmpty) {
      return [
        for (final r in exact) Map<String, dynamic>.from(r as Map),
      ];
    }
  }
  final plain = specJson['example'];
  if (plain is List) {
    return [for (final r in plain) Map<String, dynamic>.from(r as Map)];
  }
  return const [];
}
