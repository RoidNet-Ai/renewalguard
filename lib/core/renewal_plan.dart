/// What the next month costs, and what a year of the same costs.
///
/// A list of subscriptions with amounts in different cycles cannot be added up
/// as it stands: 240 a month and 4,200 a year are not comparable numbers until
/// both are turned into a year. The screen states which charges it counted, so
/// the figure can be checked against the rows below it, and it leaves out what
/// is cancelled or paused, because money that will not be taken is not a cost.
class RenewalPlan {
  const RenewalPlan({
    required this.dueSoon,
    required this.dueSoonCents,
    required this.yearCents,
    required this.countedYear,
    required this.trialsEnding,
  });

  /// Charges falling due within the window, in date order.
  final List<DueCharge> dueSoon;

  final int dueSoonCents;

  /// Every active subscription, normalised to a year.
  final int yearCents;

  /// How many subscriptions made up the yearly figure.
  final int countedYear;

  /// Active trials ending inside the window, which cost nothing today and
  /// everything later.
  final int trialsEnding;

  bool get hasAnything => dueSoon.isNotEmpty || countedYear > 0;
}

class DueCharge {
  const DueCharge({
    required this.title,
    required this.when,
    required this.cents,
    required this.isTrial,
  });
  final String title;
  final DateTime when;
  final int cents;
  final bool isTrial;
}

/// Multiplier that turns one cycle's charge into a year.
int cyclePerYear(String cycle) => switch (cycle) {
      'weekly' => 52,
      'monthly' => 12,
      'quarterly' => 4,
      'yearly' => 1,
      _ => 1,
    };

RenewalPlan renewalPlan(
  List<Map<String, dynamic>> records, {
  required DateTime now,
  String titleField = 'service',
  String amountField = 'amount',
  String dateField = 'renews',
  String cycleField = 'cycle',
  String statusField = 'status',
  String trialField = 'trial',
  DateTime? Function(String)? parse,
  int windowDays = 30,
}) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final end = today.add(Duration(days: windowDays));
  final due = <DueCharge>[];
  var year = 0;
  var counted = 0;
  var trials = 0;
  for (final r in records) {
    final status = '${r[statusField] ?? ''}';
    if (status == 'cancelled' || status == 'paused') continue;
    final raw = '${r[dateField] ?? ''}';
    final d = raw.isEmpty ? null : parse?.call(raw);
    final amount = r[amountField];
    final cents = amount is num && amount > 0 ? (amount * 100).round() : 0;
    final isTrial = r[trialField] == true;
    year += cents * cyclePerYear('${r[cycleField] ?? 'yearly'}');
    counted++;
    if (d == null) continue;
    final day = DateTime.utc(d.year, d.month, d.day);
    if (day.isBefore(today) || !day.isBefore(end)) continue;
    if (isTrial) {
      trials++;
      continue;
    }
    due.add(DueCharge(
      title: '${r[titleField] ?? ''}',
      when: day,
      cents: cents,
      isTrial: false,
    ));
  }
  due.sort((a, b) => a.when.compareTo(b.when));
  return RenewalPlan(
    dueSoon: due,
    dueSoonCents: due.fold(0, (sum, c) => sum + c.cents),
    yearCents: year,
    countedYear: counted,
    trialsEnding: trials,
  );
}
