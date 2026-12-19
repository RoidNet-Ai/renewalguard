import 'package:flutter_test/flutter_test.dart';
import 'package:renewalguard/core/seed_example.dart';

void main() {
  final spec = {
    'example': [
      {'item': 'Passport', 'amount': 0},
    ],
    'exampleI18n': {
      'ar': [
        {'item': 'جواز السفر', 'amount': 0},
      ],
      'de': [
        {'item': 'Reisepass', 'amount': 0},
      ],
    },
  };

  test('the example is the one written for that language', () {
    expect(seedExampleFor(spec, 'ar').first['item'], 'جواز السفر');
    expect(seedExampleFor(spec, 'de').first['item'], 'Reisepass');
  });

  test('a language without its own text falls back to the English example', () {
    expect(seedExampleFor(spec, 'tr').first['item'], 'Passport');
  });

  test('an app with no per-locale text still starts on its example', () {
    final plain = {
      'example': [
        {'item': 'Passport'},
      ],
    };
    expect(seedExampleFor(plain, 'ar').first['item'], 'Passport');
  });

  test('an app with no example at all seeds nothing', () {
    expect(seedExampleFor({}, 'en'), isEmpty);
  });

  test('the returned records are copies, so a seed cannot be edited in place',
      () {
    final a = seedExampleFor(spec, 'ar');
    a.first['item'] = 'changed';
    expect(seedExampleFor(spec, 'ar').first['item'], 'جواز السفر');
  });
}
