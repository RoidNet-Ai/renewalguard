/// What a merchant string is once the noise is gone.
///
/// The same subscription arrives spelled differently every month:
/// "NETFLIX.COM 866-579-7172 CA", "NETFLIX.COM CA", "SQ *NETFLIX 1234". Grouping
/// charges means deciding those are one merchant, and the raw string is kept
/// beside the cleaned one so the person can always see what the app decided
/// from.
///
/// Nothing here guesses a brand. It removes the parts of the string that are
/// not the merchant's name - the card-network prefix, the store number, the
/// authorisation code, the reference number, a trailing state code - and folds
/// the rest to one case.
library;

/// Words a bank puts in front of the merchant name to say how the money moved.
/// Only stripped from the start, so a shop actually called "Card Kingdom"
/// keeps its name.
const List<String> _paymentMarkers = <String>[
  'POS',
  'POS PURCHASE',
  'PURCHASE',
  'DEBIT CARD',
  'DEBIT',
  'CARD',
  'VISA',
  'MASTERCARD',
  'MAESTRO',
  'AMEX',
  'PAYMENT',
  'PMT',
  'RECURRING',
  'RECURRING PAYMENT',
  'DIRECT DEBIT',
  'DIRECT',
  'SEPA',
  'LASTSCHRIFT',
  'CONTACTLESS',
  'CHIP',
  'WEB',
  'ONLINE',
  'INTERNET',
  'MOBILE',
  'SQ',
  'TST',
  'SP',
  'PP',
  'STRIPE',
  'SUMUP',
  'IYZICO',
  'PAYPAL',
  'SHOPIFY',
  'WORLDPAY',
  'ADYEN',
];

/// Words that say where or how, never which merchant.
const Set<String> _noiseTokens = <String>{
  'POS',
  'DEBIT',
  'CARD',
  'VISA',
  'MASTERCARD',
  'PURCHASE',
  'PAYMENT',
  'PAYMENTS',
  'PMT',
  'PMTS',
  'RECURRING',
  'DIRECT',
  'TRANSFER',
  'TFR',
  'SEPA',
  'LASTSCHRIFT',
  'WWW',
  'COM',
  'NET',
  'ORG',
  'CO',
  'UK',
  'US',
  'USA',
  'EU',
  'ONLINE',
  'INTERNET',
  'MOBILE',
  'STORE',
  'BILL',
  'BILLING',
  'SUBSCR',
  'SUBSCRIPTION',
  'LTD',
  'INC',
  'LLC',
  'PLC',
  'GMBH',
  'PVT',
  'INTL',
  'INTERNATIONAL',
};

const List<String> _referenceWords = <String>[
  'REF',
  'REFNO',
  'REFERENCE',
  'ID',
  'TXN',
  'TRN',
  'AUTH',
  'APPROVAL',
  'INV',
  'INVOICE',
  'ORDER',
  'ORD',
  'TERM',
  'SEQ',
  'TRACE',
];

/// The merchant's name, cleaned: upper case, no punctuation, no reference
/// numbers, no card prefix, no trailing country or state code.
///
/// Two charges with the same cleaned name are the same merchant, which is the
/// only thing the detector is allowed to assume about them.
String merchantKey(String raw) {
  var s = raw.toUpperCase();
  if (s.trim().isEmpty) return '';

  // A card mask or a store number is not the name.
  s = s.replaceAll(RegExp(r'\b[X*]{2,}\d{2,}\b'), ' ');
  s = s.replaceAll(RegExp(r'\b\d{4,}\b'), ' ');

  // "STORE#1234", "REF:88123", "12/03", "2026-01-05".
  s = s.replaceAll(RegExp(r'#\s*\w+'), ' ');
  s = s.replaceAll(RegExp(r'\b\d{1,4}[/.-]\d{1,2}([/.-]\d{2,4})?\b'), ' ');

  // Payment processors put themselves first: "SQ *COFFEE", "PAYPAL *SPOTIFY".
  // Strip the marker and keep the merchant behind it.
  var stripped = true;
  while (stripped) {
    stripped = false;
    final trimmed = s.trimLeft();
    for (final marker in _paymentMarkers) {
      if (trimmed.startsWith('$marker ') || trimmed.startsWith('$marker*')) {
        final rest = trimmed.substring(marker.length).replaceFirst(RegExp(r'^[ *]+'), '');
        if (rest.trim().isNotEmpty) {
          s = rest;
          stripped = true;
          break;
        }
      }
    }
  }

  // "REF 8812 ABC" is a reference, not a merchant.
  final words = s
      .replaceAll('&', ' AND ')
      // Letters outside A-Z are kept: a Turkish statement writes KUAFÖR and a
      // Cyrillic one writes its own alphabet, and stripping those would turn a
      // name into a fragment that matches nothing.
      .replaceAll(RegExp(r'[^A-Z0-9\u00C0-\u024F\u0370-\u04FF\u0600-\u06FF ]+'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();

  final kept = <String>[];
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (RegExp(r'^\d+$').hasMatch(word)) continue;
    if (_referenceWords.contains(word)) {
      // Drop the word and the code that follows it.
      i++;
      continue;
    }
    kept.add(word);
  }

  // A trailing country or state code ("SPOTIFY AB", "NETFLIX CA") is where the
  // charge was booked, not who took the money.
  while (kept.length > 1 && kept.last.length <= 2) {
    kept.removeLast();
  }
  // And so is a trailing dot-domain word: "NETFLIX COM" is Netflix.
  while (kept.length > 1 && _noiseTokens.contains(kept.last)) {
    kept.removeLast();
  }

  return kept.join(' ');
}

/// The cleaned name as words a person reads: "NETFLIX.COM" reads as "Netflix".
String merchantLabel(String raw) {
  final key = merchantKey(raw);
  if (key.isEmpty) return '';
  return key
      .split(' ')
      .map((w) {
        if (w.isEmpty) return w;
        // The dotted capital İ lowercases to i plus a combining dot, which
        // renders as a broken letter; it is an I here.
        final lower = w.replaceAll('İ', 'I').toLowerCase();
        return '${lower[0].toUpperCase()}${lower.substring(1)}';
      })
      .join(' ');
}

/// True when [short]'s words all appear in [long], and everything [long] adds
/// is a word that says where or how rather than which merchant.
///
/// This is how "NETFLIX COM" matches a record the person typed as "Netflix",
/// without also matching "Amazon" to "Amazon Prime", which is a different
/// subscription.
bool merchantNamesAgree(String short, String long) {
  final a = short.split(' ').where((w) => w.isNotEmpty).toSet();
  final b = long.split(' ').where((w) => w.isNotEmpty).toSet();
  if (a.isEmpty || b.isEmpty) return false;
  if (a.difference(b).isNotEmpty) return false;
  final extra = b.difference(a);
  if (extra.isEmpty) return true;
  return extra.every(_noiseTokens.contains);
}
