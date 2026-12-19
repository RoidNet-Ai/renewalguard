/// What one guest costs, from the money already on the screen.
///
/// The figure is not typed in and not held separately: it is the catering and
/// venue money the user logged, divided by the guest count they entered. That
/// matters for the case every couple hits, a guest dropped after the deposits
/// are paid: the money committed does not fall when a chair does, so the cost of
/// each remaining guest goes up. A screen that hides that is lying politely.
class GuestSummary {
  const GuestSummary({
    required this.guests,
    required this.committed,
    required this.paid,
    required this.counted,
  });

  final int guests;

  /// Catering and venue money committed, paid or not.
  final num committed;

  /// The part of it already paid, which a smaller guest list does not refund.
  final num paid;

  /// How many records made up the committed figure.
  final int counted;

  double get perGuest => guests <= 0 ? 0 : committed / guests;
}

/// One pass over one set, like every other total in these apps.
GuestSummary guestSummary(
  List<Map<String, dynamic>> records, {
  required int guests,
  required Set<String> categories,
  String categoryField = 'category',
  String amountField = 'amount',
  String paidField = 'paid',
}) {
  var committed = 0.0;
  var paid = 0.0;
  var counted = 0;
  for (final r in records) {
    if (!categories.contains('${r[categoryField] ?? ''}')) continue;
    final amount = r[amountField];
    if (amount is! num || amount <= 0) continue;
    committed += amount;
    if (r[paidField] == true) paid += amount;
    counted++;
  }
  return GuestSummary(
    guests: guests,
    committed: committed,
    paid: paid,
    counted: counted,
  );
}
