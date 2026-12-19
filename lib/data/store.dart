import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/seed_example.dart';

import '../core/l10n.dart';
import 'spec.dart';

const Map<String, String> currencySymbols = {
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'TRY': '₺',
  'SAR': 'SAR ',
  'AED': 'AED ',
  'QAR': 'QAR ',
  'KWD': 'KWD ',
  'BHD': 'BHD ',
  'OMR': 'OMR ',
  'JOD': 'JOD ',
  'EGP': 'EGP ',
  'IQD': 'IQD ',
  'SYP': 'SYP ',
  'LBP': 'LBP ',
  'LYD': 'LYD ',
  'TND': 'TND ',
  'DZD': 'DZD ',
  'MAD': 'MAD ',
  'CAD': r'CA$',
  'AUD': r'A$',
  'INR': '₹',
  'PKR': 'PKR ',
  'MYR': 'RM ',
  'IDR': 'IDR ',
  'NGN': 'NGN ',
  'ZAR': 'ZAR ',
};

const List<String> currencyList = [
  'USD', 'EUR', 'GBP', 'TRY', 'SAR', 'AED', 'QAR', 'KWD', 'BHD', 'OMR',
  'JOD', 'EGP', 'IQD', 'SYP', 'LBP', 'LYD', 'TND', 'DZD', 'MAD', 'CAD',
  'AUD', 'INR', 'PKR', 'MYR', 'IDR', 'NGN', 'ZAR',
];

String groupDigits(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String formatAmount(num value, String currency) {
  final negative = value < 0;
  final abs = value.abs().toDouble();
  final fixed = abs == abs.roundToDouble()
      ? abs.toStringAsFixed(0)
      : abs.toStringAsFixed(2);
  final parts = fixed.split('.');
  final body = parts.length > 1
      ? '${groupDigits(parts[0])}.${parts[1]}'
      : groupDigits(parts[0]);
  final symbol = currencySymbols[currency] ?? '$currency ';
  return '${negative ? '-' : ''}$symbol$body';
}

const List<String> _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _monthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String formatDate(DateTime date, bool arabic) {
  final months = arabic ? _monthsAr : _monthsEn;
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String isoDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

DateTime? parseDate(Object? value) {
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}

class AppController extends ChangeNotifier {
  AppController._(this.spec, this.content, this._prefs) {
    _stringsEn = L('en', {...baseStrings['en']!, ...?spec.strings['en']});
    _stringsAr = L('ar', {...baseStrings['ar']!, ...?spec.strings['ar']});
  }

  final AppSpec spec;
  final ContentPack content;
  final SharedPreferences _prefs;
  /// Test-only: a controller built from a spec, a content pack and a prefs
  /// stub, without reading the app's assets. The app itself is always built by
  /// load(), which owns the first-run seeding; this exists so the store's rules
  /// can be tested against a state the test sets up itself rather than
  /// whichever example an app happens to ship.
  AppController.forTest(AppSpec spec, ContentPack content, SharedPreferences prefs)
      : this._(spec, content, prefs);


  late final L _stringsEn;
  late final L _stringsAr;

  String language = 'system';
  String currency = 'USD';
  List<Map<String, dynamic>> records = [];

  /// True while the app is showing the worked example it seeds on a first run.
  /// The example is marked on every record it wrote, so it can always be told
  /// apart from anything the person entered, and cleared in one go.
  bool exampleActive = false;

  Future<void> clearExample() async {
    records.removeWhere((r) => r['example'] == true);
    exampleActive = false;
    await _prefs.setBool('example_active', false);
    await _persistRecords();
    notifyListeners();
  }
  Map<String, bool> taskState = {};

  static Future<AppController> load() async {
    final specJson = jsonDecode(await rootBundle.loadString('assets/spec.json'));
    final contentJson =
        jsonDecode(await rootBundle.loadString('assets/content.json'));
    final prefs = await SharedPreferences.getInstance();
    final controller = AppController._(
      AppSpec.fromJson((specJson as Map).cast<String, dynamic>()),
      ContentPack.fromJson((contentJson as Map).cast<String, dynamic>()),
      prefs,
    );
    controller.language = prefs.getString('language') ?? 'system';
    controller.currency = prefs.getString('currency') ?? controller.spec.defaultCurrency;
    controller.records = controller._decodeRecords(prefs.getString('records'));
    // The seed speaks the same language the screen does: resolvedLanguage is
    // what every label on the page goes through, so a phone whose language the
    // app does not speak gets an English example in an English app rather than
    // German prose under English chrome.
    final example = seedExampleFor(
      specJson as Map<String, dynamic>,
      controller.resolvedLanguage,
    );
    // A first run opens on the app's own worked example, once. After that the
    // person's own records are the only ones there.
    if (controller.records.isEmpty &&
        example.isNotEmpty &&
        !(prefs.getBool('example_seeded') ?? false)) {
      controller.records = [
        for (var i = 0; i < example.length; i++)
          {
            ...example[i],
            'id': 'example-${i + 1}',
            'example': true,
          },
      ];
      await prefs.setBool('example_seeded', true);
      await prefs.setBool('example_active', true);
      await controller._persistRecords();
    }
    controller.exampleActive =
        prefs.getBool('example_active') ?? false;
    controller.taskState = controller._decodeTasks(prefs.getString('tasks'));
    return controller;
  }

  List<Map<String, dynamic>> _decodeRecords(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final data = jsonDecode(raw);
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    } catch (_) {
      // A corrupt store must not stop the app from opening.
    }
    return [];
  }

  Map<String, bool> _decodeTasks(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final data = jsonDecode(raw);
      if (data is Map) {
        return data.map((k, v) => MapEntry(k.toString(), v == true));
      }
    } catch (_) {
      // Same: an unreadable progress map is an empty one.
    }
    return {};
  }

  String get resolvedLanguage {
    if (language == 'en' || language == 'ar') return language;
    return ui.PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  }

  bool get arabic => resolvedLanguage == 'ar';

  L get strings => arabic ? _stringsAr : _stringsEn;

  Future<void> setLanguage(String value) async {
    language = value;
    await _prefs.setString('language', value);
    notifyListeners();
  }

  Future<void> setCurrency(String value) async {
    currency = value;
    await _prefs.setString('currency', value);
    notifyListeners();
  }

  // Records ---------------------------------------------------------------

  List<Map<String, dynamic>> get sortedRecords {
    final list = [...records];
    final dateField = spec.record.dateField;
    list.sort((a, b) {
      final da = parseDate(a[dateField]) ?? DateTime(1970);
      final db = parseDate(b[dateField]) ?? DateTime(1970);
      final cmp = db.compareTo(da);
      if (cmp != 0) return cmp;
      return '${b['createdAt']}'.compareTo('${a['createdAt']}');
    });
    return list;
  }

  bool isDone(Map<String, dynamic> record) {
    final field = spec.record.doneField;
    if (field.isEmpty) return false;
    return record[field] == true;
  }

  num amountOf(Map<String, dynamic> record) {
    final value = record[spec.record.amountField];
    if (value is num) return value;
    if (value is String) return num.tryParse(value) ?? 0;
    return 0;
  }

  num totalAll() => records.fold<num>(0, (sum, r) => sum + amountOf(r));

  num totalThisMonth() {
    final now = DateTime.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year && date.month == now.month;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  num totalThisYear() {
    final now = DateTime.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  List<Map<String, dynamic>> upcoming({int days = 45}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(Duration(days: days));
    final list = records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      return !day.isBefore(today) && !day.isAfter(limit);
    }).toList();
    list.sort((a, b) {
      final da = parseDate(a[spec.record.dateField])!;
      final db = parseDate(b[spec.record.dateField])!;
      return da.compareTo(db);
    });
    return list;
  }

  int overdueCount() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      final done = isDone(r);
      return day.isBefore(today) && !done;
    }).length;
  }

  Map<String, num> groupTotals() {
    final map = <String, num>{};
    final groupField = spec.record.groupField;
    for (final record in records) {
      // Keyed by what is stored, so two records that belong together always
      // land in one row; the screen turns the key into words.
      final key = '${record[groupField] ?? ''}'.trim();
      map[key] = (map[key] ?? 0) + amountOf(record);
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries) e.key: e.value};
  }

  /// True for a record the app seeded as its worked example. The example is
  /// read-only: editing it in place would either be wiped by Clear or silently
  /// fork into the person's own list, and both lose their work.
  static bool isExampleRecord(Map<String, dynamic> record) =>
      record['example'] == true;

  /// A real record made from the example: same values, a fresh id, no example
  /// mark. This is the only way out of the example, and it is explicit.
  Future<Map<String, dynamic>> startFromExample(Map<String, dynamic> record) async {
    final copy = Map<String, dynamic>.from(record)
      ..remove('example')
      ..['id'] = DateTime.now().microsecondsSinceEpoch.toString();
    records.add(copy);
    await _persistRecords();
    notifyListeners();
    return copy;
  }

  Future<void> saveRecord(Map<String, dynamic> record) async {
    final id = record['id'];
    final index = records.indexWhere((r) => r['id'] == id);
    if (index >= 0 && isExampleRecord(records[index]) && !isExampleRecord(record)) {
      // An edit aimed at an example becomes a real record instead of
      // overwriting the example in place: the example stays, and the person's
      // change is theirs and survives Clear.
      records.add(record);
    } else if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    await _persistRecords();
    notifyListeners();
  }

  Future<void> deleteRecord(String id) async {
    records.removeWhere((r) => r['id'] == id);
    await _persistRecords();
    notifyListeners();
  }

  Future<void> _persistRecords() async {
    await _prefs.setString('records', jsonEncode(records));
  }

  bool get atFreeLimit => records.length >= spec.freeLimit;

  // Checklist progress -----------------------------------------------------

  bool taskDone(String id) => taskState[id] == true;

  Future<void> toggleTask(String id) async {
    taskState[id] = !(taskState[id] ?? false);
    await _prefs.setString('tasks', jsonEncode(taskState));
    notifyListeners();
  }

  int chapterDone(ChapterSpec chapter) => chapter.items.fold(
        0,
        (sum, item) =>
            sum + item.tasks.where((t) => taskDone(t.id)).length,
      );

  int get totalDone => taskState.values.where((v) => v).length;

  Future<void> markChapter(ChapterSpec chapter, bool done) async {
    for (final item in chapter.items) {
      for (final task in item.tasks) {
        taskState[task.id] = done;
      }
    }
    await _prefs.setString('tasks', jsonEncode(taskState));
    notifyListeners();
  }

  // Backup -----------------------------------------------------------------

  String backupJson() => jsonEncode({
        'app': spec.id,
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'records': records,
        'tasks': taskState,
        'settings': {'language': language, 'currency': currency},
      });

  Future<bool> restoreJson(String raw) async {
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return false;
      if ('${data['app']}' != spec.id) return false;
      final incoming = data['records'];
      if (incoming is List) {
        records = incoming
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
      final tasks = data['tasks'];
      if (tasks is Map) {
        taskState = tasks.map((k, v) => MapEntry(k.toString(), v == true));
      }
      final settings = data['settings'];
      if (settings is Map) {
        if (settings['language'] is String) language = '${settings['language']}';
        if (settings['currency'] is String) currency = '${settings['currency']}';
        await _prefs.setString('language', language);
        await _prefs.setString('currency', currency);
      }
      await _persistRecords();
      await _prefs.setString('tasks', jsonEncode(taskState));
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}
