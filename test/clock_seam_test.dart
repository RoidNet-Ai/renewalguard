import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A screen that reads DateTime.now() directly cannot be frozen by a test, so
/// any frame of it asserts the day it was shot: a countdown slides one day per
/// day, a "renews in" line moves, and the diff looks like drift with no commit to
/// blame. Every read of the wall clock goes through clock.now() instead, which is
/// the real time in production and a fixed instant under withClock in the
/// store-shot harness.
///
/// This is the guard that keeps it a rule rather than a convention. It checks
/// both halves: no lib/ file may read the wall clock directly, and the capture
/// harness must still pin the clock. A pin without this test decays - someone
/// adds a read six months from now, the captures move, and nobody knows why.
void main() {
  test('lib/ reads the clock through the clock package, never DateTime.now()', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.readAsStringSync().contains('DateTime.now()')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'these files read the wall clock directly: '
            '${offenders.join(', ')}. Use clock.now() and import '
            'package:clock/clock.dart.');
  });

  test('the store-shot harness pins the clock', () {
    final shots = File('test/store_shots_test.dart').readAsStringSync();
    expect(shots.contains('withClock(Clock.fixed(kShotAt)'), isTrue,
        reason: 'store_shots_test.dart no longer freezes the clock, so every '
            'frame it writes asserts the day it was shot. Wrap the capture '
            'body in withClock(Clock.fixed(kShotAt), ...).');
    expect(RegExp(r'final DateTime kShotAt\s*=').hasMatch(shots), isTrue,
        reason: 'store_shots_test.dart lost the kShotAt instant the pin uses.');
  });
}
