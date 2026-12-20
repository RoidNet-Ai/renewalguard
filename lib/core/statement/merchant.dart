/// The merchant behind a statement description.
///
/// A statement line is written for a card network, not for a person:
/// `POS DEBIT SPOTIFY AB 1234 XX`, `SQ *BLUE BOTTLE 0912`, `PAYPAL *STEAM
/// GAMES`. Grouping on that string finds nothing, because the same merchant
/// writes a different line every month, so the noise is stripped first: the
/// channel words, the terminal and reference numbers, and the company suffix
/// that makes `SPOTIFY AB` and `SPOTIFY` two names instead of one.
///
/// What survives is a key, and the key is what the person sees as the cleaned
/// name with the statement's own words under it. Nothing here decides that two
/// charges are the same subscription: that is [detectRecurring]'s job, and two
/// different merchants that clean to one name are told apart there.
library;

/// Words a card network or a bank puts on a line, none of which name a merchant.
const _noise = <String>{
  'pos', 'debit', 'credit', 'card', 'purchase', 'payment', 'pmt', 'pmts',
  'sq', 'pp', 'sp', 'tst', 'toast', 'wix', 'shopify',
  'visa', 'mastercard', 'maestro', 'amex', 'contactless', 'sepa', 'dd',
  'direct', 'online', 'web', 'internet', 'ref', 'reference', 'txn',
  'transaction', 'shop', 'store', 'terminal', 'atm', 'cash', 'withdrawal',
  'fee', 'fees', 'order', 'www', 'http', 'https', 'com',
  // Country and network suffixes.
  'uk', 'gb', 'ie', 'de', 'tr', 'ae', 'sa', 'fr', 'nl', 'es', 'it', 'pl',
  'se', 'no', 'dk', 'fi', 'be', 'at', 'ch', 'ca', 'au', 'nz', 'in', 'pk',
  'eg', 'jo', 'kw', 'qa', 'bh', 'om', 'ly', 'tn', 'dz', 'ma', 'iq', 'sy',
  'lb', 'us', 'eu',
  // Company forms.
  'ltd', 'limited', 'inc', 'llc', 'gmbh', 'bv', 'nv', 'plc', 'corp', 'co',
  'sarl', 'sas', 'ag', 'oy', 'ab', 'pty', 'pte', 'kk', 'spa', 'srl', 'sal',
  'tld',
  // Words that describe the billing, not the seller.
  'subscription', 'subscriptions', 'subs', 'recurring', 'monthly', 'annual',
  'yearly', 'trial', 'invoice', 'bill', 'billing', 'account', 'acct',
};

final _diacritics = RegExp(r'[\u064B-\u0652\u0670\u06D6-\u06ED]');
final _digitToken = RegExp(r'^\d+$');
final _referenceToken = RegExp(r'^[a-z]{0,3}\d{2,}$');
final _notLetter = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _hasDigit = RegExp(r'\d');

/// The key two charges have to share to be considered the same merchant.
String normalizeMerchant(String raw) {
  var s = raw.toLowerCase();
  s = s.replaceAll(_diacritics, '');
  // The same Arabic name written with a different hamza or a final ya is the
  // same merchant; a card network is not careful about which form it sends.
  s = s.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  s = s.replaceAll(_notLetter, ' ');

  final kept = <String>[];
  for (final token in s.split(' ')) {
    if (token.isEmpty) continue;
    if (token.length < 2) continue;
    // A placeholder a terminal writes instead of a number: xx, xxx.
    if (RegExp(r'^(.)\1+$').hasMatch(token)) continue;
    if (_noise.contains(token)) continue;
    if (_digitToken.hasMatch(token)) continue;
    if (_referenceToken.hasMatch(token)) continue;
    // A token with a digit in it is a reference the network attached to the
    // line: AUDIBLE*AB1CD2EF3, DROPBOX*2A3B4C. The merchant name is the words.
    if (_hasDigit.hasMatch(token)) continue;
    // NETFLIX.COM NETFLIX.COM CA is one merchant written twice on one line.
    if (kept.isNotEmpty && kept.last == token) continue;
    kept.add(token);
  }
  if (kept.isEmpty) {
    // Nothing survived: group on what the line says rather than on nothing, so
    // an unrecognised merchant still groups with itself.
    final fallback = raw.toLowerCase().replaceAll(_notLetter, ' ').trim();
    return fallback;
  }
  return kept.join(' ');
}

/// The cleaned key as a name a person can read: `spotify` reads as `Spotify`.
String merchantLabel(String key) {
  return key
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w.length == 1 ? w.toUpperCase() : w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
