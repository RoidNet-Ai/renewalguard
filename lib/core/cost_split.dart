/// Who owes whom, from the shared costs in one period.
///
/// Two things this refuses to do, because both make a real bill wrong:
///
/// A settled cost does not move the balance. "Settled" means the two parents
/// already squared that one, so counting it again would bill it twice. What
/// moves the balance is the unsettled costs only, and the sentence on screen
/// says so rather than leaving the reader to work out why the total is larger
/// than the amount owed.
///
/// The arithmetic is in cents, not doubles. Half of 19,492.50 is 9,746.25, but
/// half of an odd number of cents cannot be split, and a balance built from
/// doubles drifts by a cent or two across a month. The odd cent stays with the
/// parent who paid it, so the two halves always add up to the amount paid.
class CostSplit {
  const CostSplit({
    required this.mineCents,
    required this.theirsCents,
    required this.jointCents,
    required this.unsettledMineCents,
    required this.unsettledTheirsCents,
    required this.unsettledCount,
    required this.settledCount,
  });

  /// Shared costs this parent paid, all of them, settled or not.
  final int mineCents;

  /// Shared costs the other parent paid.
  final int theirsCents;

  /// Costs paid jointly, which nothing is owed on.
  final int jointCents;

  /// The part of each side not yet squared.
  final int unsettledMineCents;
  final int unsettledTheirsCents;

  final int unsettledCount;
  final int settledCount;

  int get totalCents => mineCents + theirsCents + jointCents;

  /// Half of what this parent paid and is not yet squared, rounded down, so the
  /// odd cent stays with the payer.
  int get myHalfCents => unsettledMineCents ~/ 2;

  /// The other side, rounded down the same way.
  int get theirHalfCents => unsettledTheirsCents ~/ 2;

  /// Positive: the other parent owes this one. Negative: this one owes.
  int get balanceCents => myHalfCents - theirHalfCents;

  bool get even => balanceCents == 0;

  bool get hasAnything => totalCents > 0 || unsettledCount > 0;
}

/// One pass over the period's records. Kind names the expense rows, parent
/// names the payer, amount is money, settled says whether it is squared.
CostSplit costSplit(
  List<Map<String, dynamic>> records, {
  required String kindField,
  required String parentField,
  required String amountField,
  required String settledField,
  String expenseKind = 'expense',
  DateTime? from,
  DateTime? to,
  String dateField = 'date',
  DateTime? Function(String)? parse,
}) {
  var mine = 0, theirs = 0, joint = 0, unsettledMine = 0, unsettledTheirs = 0;
  var unsettledCount = 0, settledCount = 0;
  for (final r in records) {
    if ('${r[kindField] ?? ''}' != expenseKind) continue;
    final amount = r[amountField];
    if (amount is! num || amount <= 0) continue;
    if (from != null || to != null) {
      final raw = '${r[dateField] ?? ''}';
      final d = parse?.call(raw);
      if (d == null) continue;
      if (from != null && d.isBefore(from)) continue;
      if (to != null && !d.isBefore(to)) continue;
    }
    final cents = (amount * 100).round();
    final who = '${r[parentField] ?? 'shared'}';
    switch (who) {
      case 'me':
        mine += cents;
        if (r[settledField] == true) {
          settledCount++;
        } else {
          unsettledMine += cents;
          unsettledCount++;
        }
      case 'other':
        theirs += cents;
        if (r[settledField] == true) {
          settledCount++;
        } else {
          unsettledTheirs += cents;
          unsettledCount++;
        }
      default:
        joint += cents;
        if (r[settledField] == true) {
          settledCount++;
        } else {
          unsettledCount++;
        }
    }
  }
  return CostSplit(
    mineCents: mine,
    theirsCents: theirs,
    jointCents: joint,
    unsettledMineCents: unsettledMine,
    unsettledTheirsCents: unsettledTheirs,
    unsettledCount: unsettledCount,
    settledCount: settledCount,
  );
}
