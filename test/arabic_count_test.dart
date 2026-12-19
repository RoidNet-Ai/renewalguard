import 'package:flutter_test/flutter_test.dart';

import 'package:renewalguard/core/l10n.dart';

/// A counted noun in Arabic follows the number, and the rule is not optional:
/// 3 to 10 takes the plural (خطوات), 11 and up takes the singular (خطوةً), and
/// 1 and 2 have their own forms. The kit printed "7 من 7 خطوة" on a store frame
/// in Arabic, which is the language most of the customers read.
void main() {
  test('the step count follows the number in Arabic', () {
    final ar = L('ar', baseStrings['ar']!);
    String steps(int total) =>
        ar.tn('stepsDone', total, {'done': '$total', 'total': '$total'});

    expect(steps(1), '1 من 1 خطوة');
    expect(steps(2), '2 من 2 خطوتين');
    expect(steps(7), '7 من 7 خطوات');
    expect(steps(10), '10 من 10 خطوات');
    expect(steps(11), '11 من 11 خطوةً');
    expect(steps(41), '41 من 41 خطوةً');

    final en = L('en', baseStrings['en']!);
    expect(en.tn('stepsDone', 7, {'done': '3', 'total': '7'}), '3 of 7 steps');
    expect(en.tn('stepsDone', 1, {'done': '0', 'total': '1'}), '0 of 1 step');
  });
}
