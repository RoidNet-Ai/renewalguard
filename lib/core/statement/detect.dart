/// Turns a statement's transactions into the repeating charges in them.
///
/// The rule is fixed: normalise the merchant string, and a monthly charge is
/// three or more charges from the same merchant with the amount within 2% and
/// the day of the month within three days; an annual charge is two charges
/// twelve months apart; a price rise is the same merchant and the same day with
/// one change held two cycles, and it is one charge with a price history rather
/// than two; anything else that repeats is irregular and is shown separately,
/// off by default.
///
/// The mechanics the rule leaves open are written down here rather than chosen
/// per case: money arriving never counts as a charge, a 2% band is measured
/// against the first charge of its price level, the day window is measured
/// against the expected date rather than the number, one missed cycle is still
/// the same monthly charge (a gap of up to 62 days) while two missed cycles end
/// it, and a clean switch of amount is a price rise only when the old amount
/// stops before the new one starts - two merchants that clean to the same name
/// and charge in the same week keep running side by side, so they stay two.
library;

import 'merchant.dart';
import 'statement.dart';

enum SeriesKind { monthly, annual, irregular }

/// One amount held for a run of charges: a price history is a list of these.
class PricePeriod {
  const PricePeriod({
    required this.amount,
    required this.from,
    required this.charges,
  });

  final double amount;
  final DateTime from;
  final int charges;
}

class DetectedSeries {
  DetectedSeries({
    required this.merchant,
    required this.label,
    required this.rawMerchant,
    required this.kind,
    required this.prices,
    required this.dates,
  });

  /// The cleaned merchant key the charges were grouped under.
  final String merchant;

  /// What to show as the name, cleaned but readable.
  final String label;

  /// The statement's own words for the latest charge, shown under [label] so a
  /// wrong grouping is visible rather than hidden behind a tidy name.
  final String rawMerchant;

  final SeriesKind kind;
  final List<PricePeriod> prices;
  final List<DateTime> dates;

  double get amount => prices.last.amount;
  int get charges => dates.length;
  DateTime get first => dates.first;
  DateTime get last => dates.last;
  bool get priceChanged => prices.length > 1;

  /// The date the next charge is due, or null for an irregular repeat, which
  /// has no schedule to predict.
  DateTime? get nextExpected => switch (kind) {
        SeriesKind.monthly => addMonthsClamped(last, 1),
        SeriesKind.annual => addMonthsClamped(last, 12),
        SeriesKind.irregular => null,
      };

  /// A stable identity for "not a charge I care about", so a dismissal survives
  /// the next import: the merchant, the day it lands on, and the amount it
  /// first charged. The first amount is used rather than the current one, so a
  /// price rise does not resurrect a dismissed charge.
  String get id =>
      '$merchant|${first.day}|${prices.first.amount.toStringAsFixed(2)}';
}

/// Two charges twelve months apart that are probably one renewal and cannot be
/// proved to be one: the amount changed between them, so joining them would also
/// join two unrelated charges a year apart. It is asked rather than guessed.
class AskedRenewal {
  const AskedRenewal({
    required this.id,
    required this.label,
    required this.rawMerchant,
    required this.firstDate,
    required this.firstAmount,
    required this.secondDate,
    required this.secondAmount,
  });

  final String id;
  final String label;
  final String rawMerchant;
  final DateTime firstDate;
  final double firstAmount;
  final DateTime secondDate;
  final double secondAmount;
}

class DetectionResult {
  const DetectionResult({
    required this.monthly,
    required this.annual,
    required this.irregular,
    this.asked = const [],
  });

  final List<DetectedSeries> monthly;
  final List<DetectedSeries> annual;
  final List<DetectedSeries> irregular;

  /// Renewals that changed price, waiting for the person's answer.
  final List<AskedRenewal> asked;

  /// What the person is shown without turning anything on.
  List<DetectedSeries> get onByDefault => [...monthly, ...annual];

  bool get isEmpty =>
      monthly.isEmpty && annual.isEmpty && irregular.isEmpty && asked.isEmpty;

  int get count =>
      monthly.length + annual.length + irregular.length + asked.length;
}

const double _amountTolerance = 0.02;
const int _dayWindow = 3;
const int _monthlyMinGap = 25;
const int _monthlyMaxGap = 35;
const int _skippedCycleMaxGap = 62;
const int _annualMinDays = 350;
const int _annualMaxDays = 380;

DateTime addMonthsClamped(DateTime d, int months) {
  final total = d.month - 1 + months;
  final year = d.year + (total ~/ 12);
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}

bool _sameAmount(double a, double b) {
  if (a == b) return true;
  final base = a.abs() < 0.01 ? 0.01 : a.abs();
  return (a - b).abs() / base <= _amountTolerance;
}

bool _withinDays(DateTime a, DateTime b, int days) =>
    a.difference(b).inDays.abs() <= days;

bool _sameDayOfMonth(DateTime a, DateTime b) {
  final da = a.day;
  final db = b.day;
  if ((da - db).abs() <= _dayWindow) return true;
  // The 31st and the 1st are three days apart on a short month.
  final wrapped = (da - db).abs();
  return (31 - wrapped) <= _dayWindow;
}

/// Charges grouped into runs that look like one repeating charge: the same
/// amount and a date where the next one is due.
List<List<StatementRow>> _runs(List<StatementRow> charges) {
  final runs = <List<StatementRow>>[];
  for (final charge in charges) {
    List<StatementRow>? target;
    for (final run in runs) {
      final last = run.last;
      if (!charge.date.isAfter(last.date)) continue;
      if (!_sameAmount(last.amount, charge.amount)) continue;
      final monthly = addMonthsClamped(last.date, 1);
      // One missed cycle is still the same charge, so the run survives a month
      // the merchant did not bill; two missed cycles end it.
      final skipped = addMonthsClamped(last.date, 2);
      final annual = addMonthsClamped(last.date, 12);
      if (_withinDays(charge.date, monthly, _dayWindow) ||
          _withinDays(charge.date, skipped, _dayWindow) ||
          _withinDays(charge.date, annual, _dayWindow)) {
        target = run;
        break;
      }
    }
    if (target != null) {
      target.add(charge);
    } else {
      runs.add([charge]);
    }
  }
  return runs;
}

/// Runs of one merchant where the amount changed once and the old amount stops
/// before the new one starts are the same charge at two prices.
List<List<StatementRow>> _mergePriceRises(List<List<StatementRow>> runs) {
  final sorted = [...runs]..sort((a, b) => a.first.date.compareTo(b.first.date));
  final merged = <List<StatementRow>>[];
  for (final run in sorted) {
    final prev = merged.isEmpty ? null : merged.last;
    final mergeable = prev != null &&
        prev.length >= 2 &&
        run.length >= 2 &&
        _sameDayOfMonth(prev.first.date, run.first.date) &&
        prev.last.date.isBefore(run.first.date) &&
        !_sameAmount(prev.last.amount, run.first.amount);
    if (mergeable) {
      merged.removeLast();
      merged.add([...prev, ...run]);
    } else {
      merged.add(run);
    }
  }
  return merged;
}

List<PricePeriod> _prices(List<StatementRow> run) {
  final prices = <PricePeriod>[];
  for (final charge in run) {
    if (prices.isEmpty || !_sameAmount(prices.last.amount, charge.amount)) {
      prices.add(PricePeriod(
        amount: charge.amount,
        from: charge.date,
        charges: 1,
      ));
    } else {
      final last = prices.removeLast();
      prices.add(PricePeriod(
        amount: last.amount,
        from: last.from,
        charges: last.charges + 1,
      ));
    }
  }
  return prices;
}

SeriesKind? _kind(List<StatementRow> run) {
  final gaps = <int>[];
  for (var i = 1; i < run.length; i++) {
    gaps.add(run[i].date.difference(run[i - 1].date).inDays);
  }
  if (run.length >= 3) {
    final sorted = [...gaps]..sort();
    // The shortest gap is the cadence the charge actually keeps; one long gap
    // is a cycle the merchant skipped, and two end the run instead.
    final shortest = sorted.first;
    final long = gaps.where((g) => g > _monthlyMaxGap).length;
    final inBand = gaps.every((g) => g <= _skippedCycleMaxGap);
    // The day of the month has to hold for the whole run, not only between
    // neighbours: a four-weekly shop drifts four days a month and its every
    // fourth visit lands near the same day, which is a cadence, not a date.
    final sameDay = run.every((c) => _sameDayOfMonth(run.first.date, c.date));
    if (inBand &&
        sameDay &&
        long <= 1 &&
        shortest >= _monthlyMinGap &&
        shortest <= _monthlyMaxGap) {
      return SeriesKind.monthly;
    }
    // A run that keeps no cadence is not promoted to an irregular repeat: the
    // leftover path below decides that, on a stable amount and a wide spacing,
    // so a weekly habit cannot arrive through here.
    return null;
  }
  if (run.length == 2) {
    final gap = gaps.single;
    if (gap >= _annualMinDays && gap <= _annualMaxDays) return SeriesKind.annual;
    return null;
  }
  return null;
}

DetectedSeries? _seriesFor(String merchant, List<StatementRow> run) {
  final kind = _kind(run);
  if (kind == null) return null;
  final prices = _prices(run);
  return DetectedSeries(
    merchant: merchant,
    label: merchantLabel(merchant),
    rawMerchant: run.last.description,
    kind: kind,
    prices: prices,
    dates: run.map((r) => r.date).toList(),
  );
}

/// The repeating charges in a statement, with any the person dismissed left out.
DetectionResult detectRecurring(
  List<StatementRow> rows, {
  Set<String> dismissed = const <String>{},
  Set<String> confirmedRenewals = const <String>{},
}) {
  final groups = <String, List<StatementRow>>{};
  for (final row in rows) {
    // Money arriving is never a subscription: a refund or a credit that happens
    // to equal a charge must not extend its series.
    if (row.amount >= 0) continue;
    final key = normalizeMerchant(row.description);
    if (key.isEmpty) continue;
    groups.putIfAbsent(key, () => []).add(row.copyWith(amount: -row.amount));
  }

  final monthly = <DetectedSeries>[];
  final annual = <DetectedSeries>[];
  final irregular = <DetectedSeries>[];
  final asked = <AskedRenewal>[];

  for (final entry in groups.entries) {
    final charges = [...entry.value]
      ..sort((a, b) => a.date.compareTo(b.date));
    if (charges.length < 2) continue;
    final used = <int>{};
    for (final run in _mergePriceRises(_runs(charges))) {
      final series = _seriesFor(entry.key, run);
      if (series == null) continue;
      for (final charge in run) {
        used.add(charge.line);
      }
      if (dismissed.contains(series.id)) continue;
      switch (series.kind) {
        case SeriesKind.monthly:
          monthly.add(series);
        case SeriesKind.annual:
          annual.add(series);
        case SeriesKind.irregular:
          irregular.add(series);
      }
    }
    // A renewal that changed price: two charges twelve months apart, the same
    // day, a different amount. Asked, not joined and not dropped.
    final unclaimed =
        charges.where((c) => !used.contains(c.line)).toList(growable: false);
    for (var i = 0; i < unclaimed.length; i++) {
      for (var j = i + 1; j < unclaimed.length; j++) {
        final a = unclaimed[i];
        final b = unclaimed[j];
        final gap = b.date.difference(a.date).inDays;
        if (gap < _annualMinDays || gap > _annualMaxDays) continue;
        if (!_sameDayOfMonth(a.date, b.date)) continue;
        if (_sameAmount(a.amount, b.amount)) continue;
        // A merchant with more than these two charges on that day is not a
        // renewal that changed price, it is a shop: asking about every grocery
        // bill is the same noise as inventing one.
        final sameDay = unclaimed
            .where((c) => _sameDayOfMonth(a.date, c.date))
            .length;
        if (sameDay > 2) continue;
        final id = '${entry.key}|${a.date.day}|'
            '${a.amount.toStringAsFixed(2)}|${b.amount.toStringAsFixed(2)}';
        if (dismissed.contains(id)) continue;
        if (confirmedRenewals.contains(id)) {
          annual.add(DetectedSeries(
            merchant: entry.key,
            label: merchantLabel(entry.key),
            rawMerchant: b.description,
            kind: SeriesKind.annual,
            prices: [
              PricePeriod(amount: a.amount, from: a.date, charges: 1),
              PricePeriod(amount: b.amount, from: b.date, charges: 1),
            ],
            dates: [a.date, b.date],
          ));
          continue;
        }
        asked.add(AskedRenewal(
          id: id,
          label: merchantLabel(entry.key),
          rawMerchant: b.description,
          firstDate: a.date,
          firstAmount: a.amount,
          secondDate: b.date,
          secondAmount: b.amount,
        ));
      }
    }

    // What is left repeats without a schedule. Three conditions keep a habit
    // out of it, because a supermarket or a coffee shop is not a subscription
    // and an invented one teaches the person to stop reading the screen: the
    // amount has to be the same each time (within the same 2%), the charges
    // have to be at least twenty days apart (so a weekly shop is not a repeat
    // without a schedule), and they have to span two months or more.
    final leftover =
        charges.where((c) => !used.contains(c.line)).toList(growable: false);
    if (leftover.length >= 3 &&
        leftover.every((c) => _sameAmount(leftover.first.amount, c.amount))) {
      final span = leftover.last.date.difference(leftover.first.date).inDays;
      final gaps = <int>[];
      for (var i = 1; i < leftover.length; i++) {
        gaps.add(leftover[i].date.difference(leftover[i - 1].date).inDays);
      }
      final tooClose = gaps.any((g) => g < 20);
      if (span >= 60 && !tooClose) {
        final series = DetectedSeries(
          merchant: entry.key,
          label: merchantLabel(entry.key),
          rawMerchant: leftover.last.description,
          kind: SeriesKind.irregular,
          prices: _prices(leftover),
          dates: leftover.map((r) => r.date).toList(),
        );
        if (!dismissed.contains(series.id)) irregular.add(series);
      }
    }
  }

  int byAmount(DetectedSeries a, DetectedSeries b) =>
      (b.amount * b.charges).compareTo(a.amount * a.charges);
  monthly.sort(byAmount);
  annual.sort(byAmount);
  irregular.sort(byAmount);
  asked.sort((a, b) => b.secondAmount.compareTo(a.secondAmount));
  return DetectionResult(
    monthly: monthly,
    annual: annual,
    irregular: irregular,
    asked: asked,
  );
}
