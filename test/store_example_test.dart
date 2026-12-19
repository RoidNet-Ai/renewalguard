import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:renewalguard/data/spec.dart';
import 'package:renewalguard/data/store.dart';

/// The worked example and the person's own records share one list. Three rules
/// keep that safe, and all three have been wrong at some point: adding a record
/// must not disturb the example, Clear must remove the example and nothing of
/// theirs, and editing an example must make a real record rather than overwrite
/// the example or vanish with it on the next Clear.
///
/// The controller is built with the test-only constructor so each test starts
/// from a state it wrote down, not from whatever example the app ships.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppSpec spec;
  late ContentPack content;

  setUpAll(() async {
    final specJson =
        jsonDecode(await rootBundle.loadString('assets/spec.json')) as Map<String, dynamic>;
    final contentJson =
        jsonDecode(await rootBundle.loadString('assets/content.json')) as Map<String, dynamic>;
    spec = AppSpec.fromJson(specJson);
    content = ContentPack.fromJson(contentJson);
  });

  Future<AppController> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = AppController.forTest(spec, content, prefs);
    controller.language = 'en';
    return controller;
  }

  Map<String, dynamic> row(String id,
      {bool example = false, num amount = 10, String date = '2026-01-01'}) {
    return <String, dynamic>{
      'id': id,
      if (example) 'example': true,
      spec.record.dateField: date,
      spec.record.amountField: amount,
      'createdAt': '${date}T09:00:00.000',
    };
  }

  test('a first run seeds the example in the language the screen resolves to',
      () async {
    final raw = jsonDecode(await rootBundle.loadString('assets/spec.json'))
        as Map<String, dynamic>;
    final localized = (raw['exampleI18n'] as Map?)?['ar'] as List?;
    if (localized == null || localized.isEmpty) return;

    SharedPreferences.setMockInitialValues({'language': 'ar'});
    final c = await AppController.load();
    expect(c.resolvedLanguage, 'ar');

    final seeded = c.records.where(AppController.isExampleRecord).toList();
    expect(seeded, isNotEmpty, reason: 'an Arabic first run must seed an example');
    final title = spec.record.titleField;
    expect(seeded.first[title], (localized.first as Map)[title],
        reason: 'the seeded example is not the Arabic one');
    final english = (raw['example'] as List).first as Map;
    if (english[title] != (localized.first as Map)[title]) {
      expect(seeded.first[title], isNot(english[title]),
          reason: 'an Arabic phone got the English example');
    }
  });

  test('a record added while the example shows sits with it, newest first',
      () async {
    final c = await fresh();
    c.records = [
      row('example-1', example: true, date: '2026-01-02'),
      row('example-2', example: true, date: '2026-01-01'),
    ];
    c.exampleActive = true;

    await c.saveRecord(row('mine-1', date: '2026-01-03'));

    expect(c.sortedRecords.map((r) => r['id']).toList(),
        ['mine-1', 'example-1', 'example-2']);
    expect(c.records.where(AppController.isExampleRecord).length, 2,
        reason: 'adding a record must not unmark or drop the example');
    expect(AppController.isExampleRecord(c.records.firstWhere((r) => r['id'] == 'mine-1')),
        isFalse);
    expect(c.exampleActive, isTrue,
        reason: 'the example is still on screen after adding a record');
  });

  test('Clear removes the example and leaves the person their own records',
      () async {
    final c = await fresh();
    c.records = [
      row('example-1', example: true, date: '2026-01-02'),
      row('mine-1', date: '2026-01-01'),
    ];
    c.exampleActive = true;
    await c.saveRecord(row('mine-2', date: '2026-01-03'));

    await c.clearExample();

    expect(c.records.map((r) => r['id']).toList(), ['mine-1', 'mine-2']);
    expect(c.exampleActive, isFalse);

    final prefs = await SharedPreferences.getInstance();
    final stored = (jsonDecode(prefs.getString('records')!) as List).cast<Map>();
    expect(stored.map((r) => r['id']).toList(), ['mine-1', 'mine-2'],
        reason: 'Clear must persist, so the example does not come back on relaunch');
  });

  test('editing an example makes a real record and the example survives',
      () async {
    final c = await fresh();
    final example = row('example-1', example: true, amount: 10);
    c.records = [example];
    c.exampleActive = true;

    final copy = await c.startFromExample(example);
    expect(copy['example'], isNull, reason: 'the copy is theirs, not an example');
    expect(copy['id'], isNot('example-1'), reason: 'a fresh id, not the example id');
    expect(copy[spec.record.amountField], 10, reason: 'the values carry over');

    // What the editor saves after the person changes the example's own values.
    await c.saveRecord({...copy, spec.record.amountField: 99});

    expect(c.records.length, 2);
    expect(c.records.firstWhere((r) => r['id'] == 'example-1')['example'], isTrue,
        reason: 'the example is untouched');
    expect(c.records.firstWhere((r) => r['id'] == copy['id'])[spec.record.amountField], 99);

    // The store's own guard, for a caller that keeps the example's id but drops
    // the mark: it must append rather than overwrite the example in place.
    final inPlace = row('example-1', amount: 7);
    await c.saveRecord(inPlace);
    expect(c.records.length, 3);
    expect(c.records.firstWhere((r) => r['id'] == 'example-1')['example'], isTrue,
        reason: 'the example still carries its mark');
    expect(c.records.firstWhere((r) => r['id'] == 'example-1')[spec.record.amountField], 10,
        reason: 'the example was not overwritten by the edit');
  });
}
