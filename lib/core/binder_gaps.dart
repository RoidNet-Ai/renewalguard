/// What the binder is missing, and what has gone stale.
///
/// A binder that shows four tidy cards looks complete whether or not the
/// medical section is empty and whether or not the insurance policy was last
/// reviewed three years ago. The person who needs it finds that out standing in
/// a kitchen at midnight. So the gaps are counted and named on the page itself:
/// an area with nothing recorded, a document nobody has confirmed, a review
/// date that has passed.
class BinderGaps {
  const BinderGaps({
    required this.missingAreas,
    required this.unconfirmed,
    required this.overdue,
    required this.total,
    required this.worstOverdue,
  });

  /// Area ids with no record at all, in the order the spec lists them.
  final List<String> missingAreas;

  /// Records not marked confirmed.
  final int unconfirmed;

  /// Records whose review date is before today.
  final int overdue;

  final int total;

  /// The oldest review date still in the past, which is the one to fix first.
  final DateTime? worstOverdue;

  bool get anythingWrong =>
      missingAreas.isNotEmpty || unconfirmed > 0 || overdue > 0;
}

/// One pass over the records. Dates are compared as dates, in UTC, so a review
/// due today is not called overdue by a timezone difference.
BinderGaps binderGaps(
  List<Map<String, dynamic>> records, {
  required List<String> areas,
  required DateTime now,
  String areaField = 'area',
  String doneField = 'done',
  String reviewField = 'reviewed',
  DateTime? Function(String)? parse,
}) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final seen = <String>{};
  var unconfirmed = 0;
  var overdue = 0;
  DateTime? worst;
  for (final r in records) {
    final area = '${r[areaField] ?? ''}';
    if (area.isNotEmpty) seen.add(area);
    if (r[doneField] != true) unconfirmed++;
    // An empty or malformed date is not an overdue review: it is a record
    // whose date nobody filled in, and the page already counts it as unconfirmed.
    final raw = '${r[reviewField] ?? ''}';
    if (raw.isEmpty) continue;
    DateTime? d;
    try {
      d = parse?.call(raw);
    } on FormatException {
      d = null;
    }
    if (d == null) continue;
    final day = DateTime.utc(d.year, d.month, d.day);
    if (day.isBefore(today)) {
      overdue++;
      if (worst == null || day.isBefore(worst)) worst = day;
    }
  }
  return BinderGaps(
    missingAreas: areas.where((a) => !seen.contains(a)).toList(),
    unconfirmed: unconfirmed,
    overdue: overdue,
    total: records.length,
    worstOverdue: worst,
  );
}
