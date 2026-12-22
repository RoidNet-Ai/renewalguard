/// Finding the charges that repeat, and deciding which of them are
/// subscriptions.
///
/// The rules are fixed and small on purpose:
///
/// * Monthly is three or more charges from the same merchant, each amount
///   within 2% of the last, on a day of the month within three days of the
///   others.
/// * Yearly is two charges twelve months apart.
/// * A price rise is not a second subscription. Same merchant, same day, one
///   change in amount, and it is one series carrying a price history.
/// * Anything else that keeps coming back - the shop, the barber - is a repeat
///   and not a subscription: shown apart, and not added unless the person says
///   so.
///
/// The detector never decides for the person. It produces what it found and
/// how sure it is; the screen shows the cleaned name over the raw string, and
/// every row can be relabelled or thrown away.
library;

import 'merchant.dart';
import 'statement.dart';
import 'package:clock/clock.dart';

/// How much a charge may drift and still be the same amount.
const double kAmountTolerancePercent = 2;

/// How many days a charge may drift and still be the same day of the month.
const int kDayWindow = 3;

/// One price the merchant charged, and how many charges carried it.
class PricePoint {
  const PricePoint({
    required this.from,
    required this.amount,
    required this.charges,
  });

  final DateTime from;
  final double amount;

  /// How many charges were made at this amount. A change that has been charged
  /// twice is a new price; a change charged once so far is the latest price and
  /// may still turn out to be a one-off.
  final int charges;

  bool get held => charges >= 2;
}

enum SeriesKind { monthly, annual, recurring }

/// A merchant the statement shows coming back.
class DetectedSeries {
  DetectedSeries({
    required this.key,
    required this.label,
    required this.rawSample,
    required this.kind,
    required this.history,
    required this.lastCharge,
    required this.nextCharge,
    required this.chargeDates,
    required this.rawStrings,
    this.matchedRecordId,
  });

  /// The cleaned merchant name, which is also the identity a dismissal and a
  /// label change are remembered under.
  final String key;

  /// [key] as words: "Netflix".
  final String label;

  /// The merchant string exactly as the bank wrote it, kept so the row can show
  /// what the cleaned name came from.
  final String rawSample;

  final SeriesKind kind;
  final List<PricePoint> history;
  final DateTime lastCharge;

  /// When this is expected to charge next. Null for a repeat that has no cycle
  /// worth predicting.
  final DateTime? nextCharge;
  final List<DateTime> chargeDates;
  final List<String> rawStrings;

  /// The record this series is already on the person's list as, when it is.
  final String? matchedRecordId;

  double get amount => history.last.amount;

  double? get previousAmount =>
      history.length > 1 ? history[history.length - 2].amount : null;

  bool get priceChanged => previousAmount != null &&
      (previousAmount! - amount).abs() > 0.005;

  int get chargeCount => chargeDates.length;

  /// What a year of this costs, which is the number that compares a monthly
  /// charge with a yearly one.
  double get annualCost => kind == SeriesKind.annual ? amount : amount * 12;

  DetectedSeries withKind(SeriesKind value) => DetectedSeries(
        key: key,
        label: label,
        rawSample: rawSample,
        kind: value,
        history: history,
        lastCharge: lastCharge,
        nextCharge: nextCharge,
        chargeDates: chargeDates,
        rawStrings: rawStrings,
        matchedRecordId: matchedRecordId,
      );
}

/// True when a series is offered already ticked.
///
/// Subscriptions are the thing the person came for, so they start ticked. A
/// repeat starts unticked: it is on the screen to be looked at, not to be
/// swept into the list.
bool addedByDefault(DetectedSeries series) => series.kind != SeriesKind.recurring;

/// Words that describe moving your own money rather than paying someone.
/// A transfer to savings repeats every month on the same day for the same
/// amount and would otherwise be the most confident "subscription" in the file.
const Set<String> _notMerchants = <String>{
  'TRANSFER',
  'WITHDRAWAL',
  'ATM',
  'CASH',
  'BALANCE',
  'OPENING',
  'CLOSING',
};

/// The series the statement supports, strongest first.
List<DetectedSeries> detectSeries(
  List<StatementCharge> charges, {
  Set<String> dismissed = const <String>{},
  Map<String, SeriesKind> kindOverrides = const <String, SeriesKind>{},
  List<Map<String, dynamic>> records = const <Map<String, dynamic>>[],
  String titleField = 'title',
  DateTime? today,
}) {
  final now = today ?? clock.now();
  final byMerchant = <String, List<StatementCharge>>{};
  for (final charge in charges) {
    final key = merchantKey(charge.description);
    if (key.isEmpty) continue;
    if (key.split(' ').any(_notMerchants.contains)) continue;
    byMerchant.putIfAbsent(key, () => <StatementCharge>[]).add(charge);
  }

  final found = <DetectedSeries>[];
  for (final entry in byMerchant.entries) {
    final key = entry.key;
    if (dismissed.contains(key)) continue;
    final unique = _dedupe(entry.value);
    if (unique.length < 2) continue;
    final series = _seriesFor(key, unique, now);
    if (series == null) continue;
    final override = kindOverrides[key];
    final labelled = override == null ? series : series.withKind(override);
    found.add(DetectedSeries(
      key: labelled.key,
      label: labelled.label,
      rawSample: labelled.rawSample,
      kind: labelled.kind,
      history: labelled.history,
      lastCharge: labelled.lastCharge,
      nextCharge: labelled.nextCharge,
      chargeDates: labelled.chargeDates,
      rawStrings: labelled.rawStrings,
      matchedRecordId: _matchRecord(key, records, titleField),
    ));
  }

  found.sort((a, b) {
    final rank = _rank(a.kind).compareTo(_rank(b.kind));
    if (rank != 0) return rank;
    if (a.kind == SeriesKind.recurring) return b.chargeCount.compareTo(a.chargeCount);
    return b.annualCost.compareTo(a.annualCost);
  });
  return found;
}

int _rank(SeriesKind kind) {
  switch (kind) {
    case SeriesKind.monthly:
      return 0;
    case SeriesKind.annual:
      return 1;
    case SeriesKind.recurring:
      return 2;
  }
}

/// Two rows for the same charge on the same day are one charge. Some exports
/// repeat a line; counting it twice would turn two charges into three and make
/// a monthly series out of a merchant that only charged twice.
List<StatementCharge> _dedupe(List<StatementCharge> charges) {
  final sorted = [...charges]..sort((a, b) => a.date.compareTo(b.date));
  final unique = <StatementCharge>[];
  for (final charge in sorted) {
    final last = unique.isEmpty ? null : unique.last;
    if (last != null &&
        last.date.year == charge.date.year &&
        last.date.month == charge.date.month &&
        last.date.day == charge.date.day &&
        (last.amount - charge.amount).abs() < 0.005) {
      continue;
    }
    unique.add(charge);
  }
  return unique;
}

DetectedSeries? _seriesFor(String key, List<StatementCharge> charges, DateTime now) {
  final label = merchantLabel(charges.first.description);

  // Monthly: the biggest group of charges that share a day of the month.
  List<StatementCharge>? monthly;
  var most = 0;
  for (final cluster in _dayClusters(charges)) {
    if (cluster.length < 3 || cluster.length <= most) continue;
    if (!_monthlyGaps(cluster)) continue;
    monthly = cluster;
    most = cluster.length;
  }
  if (monthly != null) {
    return _build(key, label, monthly, SeriesKind.monthly, now);
  }

  // Yearly: two charges a year apart. The amounts may differ (an insurance
  // premium is re-quoted every year), so only the timing has to agree.
  final annual = _annualRun(charges);
  if (annual != null) {
    return _build(key, label, annual, SeriesKind.annual, now);
  }

  // Everything else that keeps coming back. Three charges is the floor: two
  // charges close together are a person buying something twice.
  if (charges.length >= 3) {
    return _build(key, label, charges, SeriesKind.recurring, now);
  }
  return null;
}

DetectedSeries _build(
  String key,
  String label,
  List<StatementCharge> charges,
  SeriesKind kind,
  DateTime now,
) {
  final sorted = [...charges]..sort((a, b) => a.date.compareTo(b.date));
  final history = _priceHistory(sorted);
  return DetectedSeries(
    key: key,
    label: label.isEmpty ? key : label,
    rawSample: sorted.first.description,
    kind: kind,
    history: history,
    lastCharge: sorted.last.date,
    nextCharge: kind == SeriesKind.recurring ? null : _nextCharge(sorted.last.date, kind, now),
    chargeDates: [for (final c in sorted) c.date],
    rawStrings: [for (final c in sorted) c.description],
  );
}

/// Charges grouped by the day of the month they land on.
///
/// The day is compared as a circle: the 1st and the 31st are a day apart, not
/// thirty. The end of the month is one day, because a charge on the 31st lands
/// on the 28th in February and is still the same charge.
List<List<StatementCharge>> _dayClusters(List<StatementCharge> charges) {
  final sorted = [...charges]..sort((a, b) => a.date.compareTo(b.date));
  final clusters = <List<StatementCharge>>[];
  for (final charge in sorted) {
    var placed = false;
    for (final cluster in clusters) {
      if (_dayDistance(cluster.first.date.day, charge.date.day) <= kDayWindow) {
        cluster.add(charge);
        placed = true;
        break;
      }
    }
    if (!placed) clusters.add([charge]);
  }
  return clusters;
}

int _dayDistance(int a, int b) {
  if (a >= 28 && b >= 28) return 0;
  final raw = (a - b).abs();
  return raw > 15 ? 31 - raw : raw;
}

/// True when the gaps between the charges are months.
///
/// One gap of about two months is allowed: a month with no charge happens
/// (a failed card, a skipped billing cycle) and it does not make the merchant
/// something other than monthly.
bool _monthlyGaps(List<StatementCharge> charges) {
  if (charges.length < 3) return false;
  final sorted = [...charges]..sort((a, b) => a.date.compareTo(b.date));
  var skipped = 0;
  for (var i = 1; i < sorted.length; i++) {
    final gap = sorted[i].date.difference(sorted[i - 1].date).inDays;
    if (gap >= 25 && gap <= 36) continue;
    if (gap >= 50 && gap <= 70) {
      skipped++;
      if (skipped > 1) return false;
      continue;
    }
    return false;
  }
  return true;
}

/// The charges that pair up a year apart, if any do.
List<StatementCharge>? _annualRun(List<StatementCharge> charges) {
  final sorted = [...charges]..sort((a, b) => a.date.compareTo(b.date));
  for (var i = 1; i < sorted.length; i++) {
    final gap = sorted[i].date.difference(sorted[i - 1].date).inDays;
    if (gap >= 330 && gap <= 400 &&
        _dayDistance(sorted[i].date.day, sorted[i - 1].date.day) <= kDayWindow) {
      return [sorted[i - 1], sorted[i]];
    }
  }
  return null;
}

/// The amounts the merchant charged, in order, with the date each one started.
///
/// A change of amount is a new price, not a new subscription, so it becomes a
/// point in the history of the same series. A single charge at a different
/// amount in the middle of two equal ones is a one-off - a late fee, a
/// correction - and is folded back into the price around it instead of
/// inventing a third price.
List<PricePoint> _priceHistory(List<StatementCharge> charges) {
  final points = <PricePoint>[];
  var amount = charges.first.amount;
  var from = charges.first.date;
  var count = 0;
  for (final charge in charges) {
    if (_sameAmount(amount, charge.amount)) {
      count++;
      continue;
    }
    points.add(PricePoint(from: from, amount: amount, charges: count));
    amount = charge.amount;
    from = charge.date;
    count = 1;
  }
  points.add(PricePoint(from: from, amount: amount, charges: count));

  if (points.length < 3) return points;
  final folded = <PricePoint>[points.first];
  for (var i = 1; i < points.length; i++) {
    final point = points[i];
    final isMiddle = i < points.length - 1;
    if (point.charges == 1 && isMiddle) {
      final last = folded.removeLast();
      folded.add(PricePoint(
        from: last.from,
        amount: last.amount,
        charges: last.charges + 1,
      ));
      continue;
    }
    folded.add(point);
  }
  return folded;
}

bool _sameAmount(double a, double b) =>
    (a - b).abs() <= a.abs() * (kAmountTolerancePercent / 100) + 0.005;

/// The next date this is expected to charge, moved forward past today.
DateTime _nextCharge(DateTime last, SeriesKind kind, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  var next = kind == SeriesKind.annual
      ? _addYears(last, 1)
      : _addMonths(last, 1);
  var guard = 0;
  while (next.isBefore(today) && guard++ < 60) {
    next = kind == SeriesKind.annual ? _addYears(next, 1) : _addMonths(next, 1);
  }
  return next;
}

DateTime _addMonths(DateTime date, int months) {
  final monthIndex = date.month - 1 + months;
  final year = date.year + monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
}

DateTime _addYears(DateTime date, int years) {
  final year = date.year + years;
  final lastDay = DateTime(year, date.month + 1, 0).day;
  return DateTime(year, date.month, date.day > lastDay ? lastDay : date.day);
}

/// The record this series is already on the person's list as.
///
/// A person who typed "Netflix" by hand must not be shown "Netflix" again as
/// something new, so the cleaned names are compared, and a name that only adds
/// words like COM or BILL is the same name. "Amazon" against "Amazon Prime" is
/// not, because Prime is a different subscription.
String? _matchRecord(
  String key,
  List<Map<String, dynamic>> records,
  String titleField,
) {
  for (final record in records) {
    if (record['example'] == true) continue;
    final name = merchantKey('${record[titleField] ?? ''}');
    if (name.isEmpty) continue;
    if (name == key) return '${record['id']}';
    if (merchantNamesAgree(name, key) || merchantNamesAgree(key, name)) {
      return '${record['id']}';
    }
  }
  return null;
}
