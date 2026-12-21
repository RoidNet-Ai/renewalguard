/// Every user-facing line goes through one table per language. Arabic is
/// written as Arabic, not as English word order with Arabic words.
class L {
  L(this.code, this._map);
  final String code;
  final Map<String, String> _map;

  String t(String key, [Map<String, String> args = const {}]) {
    var value = _map[key] ?? baseStrings['en']![key] ?? key;
    args.forEach((k, v) => value = value.replaceAll('{$k}', v));
    return d(value);
  }

  /// The words for a key, or null when the table has no line for it. t()
  /// answers with the key itself so a missing line is loud in a test; a caller
  /// that built the key out of a stored value needs the quiet form, because
  /// what it built from is an id and an id must never reach the screen.
  String? find(String key) {
    final value = _map[key] ?? baseStrings['en']![key];
    return value == null ? null : d(value);
  }

  /// A counted noun, in the form its count asks for. Arabic has four: one,
  /// two, three to ten, and eleven and up. A sentence written for one number is
  /// wrong for the next. The table carries the four forms as key.one, key.two,
  /// key.few, key.many; English uses one and many.
  String tn(String key, int n, [Map<String, String>? args]) {
    final v = n.abs();
    // Nothing is its own form. A count of zero was reading as the three-to-ten
    // plural, which is wrong in both languages and only latent while every
    // counted line is guarded above zero.
    final form = v == 0
        ? 'zero'
        : !isArabic
            ? (v == 1 ? 'one' : 'many')
            : (v == 1 ? 'one' : (v == 2 ? 'two' : (v <= 10 ? 'few' : 'many')));
    // A table carries four forms, so a category can be missing. The chain ends
    // at the key name rather than printing it earlier: a missing string must
    // never put a key on the screen. Exact form, then the forms that read
    // acceptably for any count, then the bare key, then the key name.
    //
    // Known and deliberate: the app's own map is tried for few and many before
    // the base table is tried for the exact form, so an app that overrides few
    // without zero would get its own few instead of the base's zero. No app
    // overrides those keys today. When this function is next touched, try the
    // exact form in both maps first.
    final forms = <String>[
      form,
      if (form != 'few') 'few',
      if (form != 'many') 'many',
    ];
    String? picked;
    for (final f in forms) {
      final hit = _map['$key.$f'] ?? baseStrings[code]?['$key.$f'];
      if (hit != null) {
        picked = hit;
        break;
      }
    }
    var text = (picked ?? _map[key] ?? baseStrings[code]?[key] ?? key)
        .replaceAll('{n}', '$v');
    if (args != null) {
      args.forEach((k, value) => text = text.replaceAll('{$k}', value));
    }
    return d(text);
  }

  /// Latin digits in every language, and a number run kept in written order
  /// inside an Arabic sentence.
  String d(String value) {
    final latin = latinDigits(value);
    return code == 'ar' ? bidiNumbers(latin) : latin;
  }

  bool get isArabic => code == 'ar';
}

/// A due date on its own makes the reader work out whether anything is late,
/// which is the one question the row exists to answer. Today reads as today, a
/// future date as "in N days", a past one as "N days overdue", each in the form
/// its count asks for.
///
/// The difference is taken in UTC on date-only values: local time would make a
/// day 23 or 25 hours long across a daylight-saving change, and truncating that
/// is how a month boundary comes out one day short.
String dueStateLabel(L s, DateTime due, DateTime now) {
  final d = DateTime.utc(due.year, due.month, due.day);
  final t = DateTime.utc(now.year, now.month, now.day);
  final days = d.difference(t).inDays;
  if (days == 0) return s.t('dueToday');
  return days > 0 ? s.tn('dueInDays', days) : s.tn('dueOverdue', -days);
}

/// Wraps a value in Unicode isolates so a run in the other direction keeps its
/// own order inside a sentence of the opposite direction.
/// Wraps one run in FSI…PDI so its direction comes from the run itself, not
/// from the paragraph around it. Any signed number, currency figure or percent
/// built into a translated string goes through this: in an Arabic paragraph a
/// leading "+" is a neutral character and lands at the right end, which is how
/// petrecords' weight change came to read "10.3%+" on screen.
String bidiIsolated(String text) {
  if (text.isEmpty) return text;
  return '\u2068$text\u2069';
}

final RegExp _numberRun = RegExp(r'\d+(?:[.,:/-]\d+)+');

String bidiNumbers(String text) {
  if (text.isEmpty) return text;
  return text.replaceAllMapped(_numberRun, (m) => '\u2066${m[0]}\u2069');
}

const List<String> arabicIndicDigits = [
  '\u0660',
  '\u0661',
  '\u0662',
  '\u0663',
  '\u0664',
  '\u0665',
  '\u0666',
  '\u0667',
  '\u0668',
  '\u0669',
];

String latinDigits(String text) {
  if (text.isEmpty) return text;
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final idx = arabicIndicDigits.indexOf(char);
    if (idx >= 0) {
      buffer.write('$idx');
    } else if (char == '\u066B') {
      buffer.write('.');
    } else if (char == '\u066C') {
      buffer.write(',');
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

/// The chrome every app in the family shares. An app's own spec adds the
/// lines that belong to it and may override any of these.
const Map<String, Map<String, String>> baseStrings = {
  'en': {
    'tabHome': 'Home',
    'tabRecords': 'Records',
    'tabLibrary': 'Library',
    'tabTools': 'Tools',
    'tabExtra': 'More',
    'tabSettings': 'Settings',
    'tabSignature': 'Overview',
    'introSkip': 'Skip',
    'exampleTitle': 'Example, not your records.',
    'exampleBody': 'These are not your records, and nothing here was saved as yours.',
    'exampleClear': 'Clear',
    'introNext': 'Next',
    'introStart': 'Start',
    'homeThisMonth': 'This month',
    'homeUpcoming': 'Coming up',
    'homeRecent': 'Recent',
    'homeSeeAll': 'See all',
    'homeProgress': 'Your checklist',
    'homeTasksDone': '{done} of {total} done',
    'homeEmptyTitle': 'Nothing logged yet',
    'homeEmptyBody': 'Add your first record and this page fills itself in.',
    'homeAdd': 'Add',
    'searchHint': 'Search',
    'filterAll': 'All',
    'noRecordsTitle': 'No records',
    'noRecordsBody': 'Records you add are kept on this phone and work offline.',
    'recordsCount.zero': 'No records yet',
    'recordsCount.one': '{n} record',
    'recordsCount.two': '{n} records',
    'recordsCount.few': '{n} records',
    'recordsCount.many': '{n} records',
    'addRecord': 'Add',
    'editRecord': 'Edit',
    'save': 'Save',
      'startFromExample': 'Start from this example',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'deleteTitle': 'Delete this record?',
    'deleteBody': 'It is removed from this phone. This cannot be undone.',
    'requiredField': 'This field is required',
    'pickDate': 'Pick a date',
    'optional': 'Optional',
    'choosePhoto': 'Add a photo',
    'removePhoto': 'Remove photo',
    'exported': 'Saved',
    'exportFailed': 'Could not save the file',
    'chapters': 'Chapters',
    'itemsCount.zero': 'No items yet',
    'itemsCount.one': '{n} item',
    'itemsCount.two': '{n} items',
    'itemsCount.few': '{n} items',
    'itemsCount.many': '{n} items',
    'tasksDone': '{done} of {total}',
    'stepsDone': '{done} of {total} steps',
    'stepsDone.one': '{done} of {total} step',
    'stepsDone.two': '{done} of {total} steps',
    'stepsDone.few': '{done} of {total} steps',
    'stepsDone.many': '{done} of {total} steps',
    'copyAsText': 'Copy as text',
    'pendingMoney': '{amount} is pending approval, not in the total.',
    'copied': 'Copied. Paste it into a message.',
    'notFilled': 'Not filled in',
    'clearField': 'Clear',
    'markAll': 'Mark all done',
    'resetProgress': 'Clear progress',
    'calculate': 'Calculate',
    'reset': 'Reset',
    'result': 'Result',
    'inputsMissing': 'Fill the fields to see a result',
    'language': 'Language',
    'languageSystem': 'Phone language',
    'currency': 'Currency',
    'dataTitle': 'Your data',
    'exportCsv': 'Export CSV',
    'exportPdf': 'Export PDF',
    'backup': 'Save a backup',
    'restore': 'Restore a backup',
    'restoreHint': 'Paste a backup you saved earlier.',
    'restoreDone': 'Backup restored',
    'restoreFailed': 'That backup could not be read',
    'aboutTitle': 'About',
    'privacyTitle': 'Privacy',
    'privacyBody':
        'Everything you enter stays on this phone. No account, no sign-in, no analytics, no server. Ads are served by Google and are off if you unlock Pro.',
    'version': 'Version',
    'restorePurchases': 'Restore purchases',
    'proTitle': 'Unlock everything',
    'proBody': 'One payment. No subscription, no renewal, nothing to cancel.',
    'proCta': 'Unlock',
    'proRestore': 'I already paid',
    'proUnavailable': 'The store is not reachable right now',
    'proThanks': 'Unlocked. Thank you.',
    'proActive': 'Unlocked',
    'freeLimitTitle': 'Free limit reached',
    'freeLimitBody':
        'The free version keeps {n} records. Unlock Pro for unlimited records, PDF export and no ads.',
    'unlockPro': 'Unlock Pro',
    'adsOff': 'No ads',
    'notNow': 'Not now',
    'yes': 'Yes',
    'no': 'No',
    'close': 'Close',
    'done': 'Done',
    'today': 'Today',
    'tomorrow': 'Tomorrow',
    'overdue': 'Overdue',
    'dueIn': 'In {n} days',
    'days': 'days',
    'none': 'None',
    'total': 'Total',
    'average': 'Average',
    'count': 'Count',
  'dueToday': 'today',
  'dueInDays.one': 'in {n} day',
  'dueInDays.two': 'in {n} days',
  'dueInDays.few': 'in {n} days',
  'dueInDays.many': 'in {n} days',
  'dueOverdue.one': '{n} day past',
  'dueOverdue.two': '{n} days past',
  'dueOverdue.few': '{n} days past',
  'dueOverdue.many': '{n} days past',
    'month': 'Month',
    'year': 'Year',
    'thisYear': 'This year',
    'notes': 'Notes',
    'of': 'of',
    'seeAll': 'See all',
    'saved': 'Saved',
    'deleted': 'Deleted',
    'undo': 'Undo',
    'error': 'Something went wrong',
    'sum': 'Sum',
    'allTime': 'All time',
    'last30': 'Last 30 days',
    'searchEmpty': 'Nothing matches that search',
    'searchEmptyBody': 'Try a shorter word, or clear the filters above.',
    'addFirst': 'Add the first one',
    'open': 'Open',
    'more': 'More',
    'edit': 'Edit',
    'share': 'Share',
    'items': 'items',
    'progress': 'Progress',
    'reference': 'Reference',
    'inLibrary': 'Open the library',
    'yourRecords': 'Your records',
    'byGroup': 'By group',
    'toolsTitle': 'Calculators',
    'toolsIntro': 'Every figure is computed on this phone from what you type.',
    'libraryIntro': 'Reference material, checklists and templates, kept offline.',
    'storedOnPhone': 'Kept on this phone only. No account, no upload.',
    'proBenefit1': 'Unlimited records',
    'proBenefit2': 'PDF and CSV export',
    'proBenefit3': 'No ads',
    'intro1Title': 'Everything in one place',
    'intro1Body': 'A record takes fifteen seconds to add and works with no connection.',
    'intro2Title': 'Know what is coming',
    'intro2Body': 'Dates, totals and reminders are worked out for you as you add records.',
    'intro3Title': 'A library that stays useful',
    'intro3Body': 'Checklists and guides written for the job, in Arabic and English.',

  },
  'ar': {
    'tabHome': 'الرئيسية',
    'tabRecords': 'السجلات',
    'tabLibrary': 'المكتبة',
    'tabTools': 'الأدوات',
    'tabExtra': 'المزيد',
    'tabSettings': 'الإعدادات',
    'tabSignature': 'نظرة عامة',
    'introSkip': 'تخطي',
    'exampleTitle': 'مثال، لا سجلاتك.',
    'exampleBody': 'هذه ليست سجلاتك، ولم يُحفظ شيء منها لك.',
    'exampleClear': 'امسح',
    'introNext': 'التالي',
    'introStart': 'ابدأ',
    'homeThisMonth': 'هذا الشهر',
    'homeUpcoming': 'القادم',
    'homeRecent': 'الأحدث',
    'homeSeeAll': 'الكل',
    'homeProgress': 'قائمتك',
    'homeTasksDone': '{done} من {total} مكتمل',
    'homeEmptyTitle': 'لا يوجد شيء بعد',
    'homeEmptyBody': 'أضف أول سجل وستمتلئ هذه الصفحة تلقائياً.',
    'homeAdd': 'إضافة',
    'searchHint': 'بحث',
    'filterAll': 'الكل',
    'noRecordsTitle': 'لا توجد سجلات',
    'noRecordsBody': 'السجلات التي تضيفها تبقى على هذا الهاتف وتعمل دون إنترنت.',
    'recordsCount.zero': 'لا توجد سجلات بعد',
    'recordsCount.one': 'سجل واحد',
    'recordsCount.two': 'سجلان',
    'recordsCount.few': '{n} سجلات',
    'recordsCount.many': '{n} سجلاً',
    'addRecord': 'إضافة',
    'editRecord': 'تعديل',
    'save': 'حفظ',
      'startFromExample': 'ابدأ من هذا المثال',
    'cancel': 'إلغاء',
    'delete': 'حذف',
    'deleteTitle': 'حذف هذا السجل؟',
    'deleteBody': 'سيُحذف من هذا الهاتف، ولا يمكن التراجع.',
    'requiredField': 'هذا الحقل مطلوب',
    'pickDate': 'اختر تاريخاً',
    'optional': 'اختياري',
    'choosePhoto': 'إضافة صورة',
    'removePhoto': 'إزالة الصورة',
    'exported': 'تم الحفظ',
    'exportFailed': 'تعذر حفظ الملف',
    'chapters': 'الفصول',
    'itemsCount.zero': 'لا توجد عناصر بعد',
    'itemsCount.one': 'عنصر واحد',
    'itemsCount.two': 'عنصران',
    'itemsCount.few': '{n} عناصر',
    'itemsCount.many': '{n} عنصراً',
    'tasksDone': '{done} من {total}',
    'stepsDone': '{done} من {total} خطوة',
    'stepsDone.one': '{done} من {total} خطوة',
    'stepsDone.two': '{done} من {total} خطوتين',
    'stepsDone.few': '{done} من {total} خطوات',
    'stepsDone.many': '{done} من {total} خطوةً',
    'copyAsText': 'انسخ كنص',
    'pendingMoney': '{amount} بانتظار الموافقة، وليست في الإجمالي.',
    'copied': 'تم النسخ. الصقه في رسالة.',
    'notFilled': 'غير مُدخل',
    'clearField': 'امسح',
    'markAll': 'تحديد الكل',
    'resetProgress': 'مسح التقدم',
    'calculate': 'احسب',
    'reset': 'إعادة',
    'result': 'النتيجة',
    'inputsMissing': 'أكمل الحقول لعرض النتيجة',
    'language': 'اللغة',
    'languageSystem': 'لغة الهاتف',
    'currency': 'العملة',
    'dataTitle': 'بياناتك',
    'exportCsv': 'تصدير CSV',
    'exportPdf': 'تصدير PDF',
    'backup': 'حفظ نسخة احتياطية',
    'restore': 'استعادة نسخة',
    'restoreHint': 'الصق نسخة احتياطية حفظتها سابقاً.',
    'restoreDone': 'تمت الاستعادة',
    'restoreFailed': 'تعذر قراءة هذه النسخة',
    'aboutTitle': 'عن التطبيق',
    'privacyTitle': 'الخصوصية',
    'privacyBody':
        'كل ما تدخله يبقى على هذا الهاتف. لا حساب، ولا تسجيل دخول، ولا تحليلات، ولا خادم. الإعلانات من Google وتُطفأ عند فتح النسخة الكاملة.',
    'version': 'الإصدار',
    'restorePurchases': 'استعادة المشتريات',
    'proTitle': 'افتح كل شيء',
    'proBody': 'دفعة واحدة. بلا اشتراك، بلا تجديد، ولا شيء لإلغائه.',
    'proCta': 'افتح',
    'proRestore': 'دفعت سابقاً',
    'proUnavailable': 'المتجر غير متاح الآن',
    'proThanks': 'تم الفتح. شكراً لك.',
    'proActive': 'مفتوح',
    'freeLimitTitle': 'بلغت حد النسخة المجانية',
    'freeLimitBody':
        'النسخة المجانية تحفظ {n} سجلات. افتح النسخة الكاملة لسجلات بلا حد، وتصدير PDF، وبلا إعلانات.',
    'unlockPro': 'افتح النسخة الكاملة',
    'adsOff': 'بلا إعلانات',
    'notNow': 'ليس الآن',
    'yes': 'نعم',
    'no': 'لا',
    'close': 'إغلاق',
    'done': 'تم',
    'today': 'اليوم',
    'tomorrow': 'غداً',
    'overdue': 'متأخر',
    'dueIn': 'بعد {n} يوم',
    'days': 'يوم',
    'none': 'لا شيء',
    'total': 'الإجمالي',
    'average': 'المتوسط',
    'count': 'العدد',
  'dueToday': 'اليوم',
  'dueInDays.one': 'بعد يوم واحد',
  'dueInDays.two': 'بعد يومين',
  'dueInDays.few': 'بعد {n} أيام',
  'dueInDays.many': 'بعد {n} يوماً',
  'dueOverdue.one': 'متأخر يوماً واحداً',
  'dueOverdue.two': 'متأخر يومين',
  'dueOverdue.few': 'متأخر {n} أيام',
  'dueOverdue.many': 'متأخر {n} يوماً',
    'month': 'شهر',
    'year': 'سنة',
    'thisYear': 'هذه السنة',
    'notes': 'ملاحظات',
    'of': 'من',
    'seeAll': 'عرض الكل',
    'saved': 'تم الحفظ',
    'deleted': 'تم الحذف',
    'undo': 'تراجع',
    'error': 'حدث خطأ',
    'sum': 'المجموع',
    'allTime': 'كل الوقت',
    'last30': 'آخر 30 يوم',
    'searchEmpty': 'لا شيء يطابق هذا البحث',
    'searchEmptyBody': 'جرّب كلمة أقصر، أو امسح المرشحات أعلاه.',
    'addFirst': 'أضف الأول',
    'open': 'فتح',
    'more': 'المزيد',
    'edit': 'تعديل',
    'share': 'مشاركة',
    'items': 'عناصر',
    'progress': 'التقدم',
    'reference': 'مرجع',
    'inLibrary': 'افتح المكتبة',
    'yourRecords': 'سجلاتك',
    'byGroup': 'حسب المجموعة',
    'toolsTitle': 'الحاسبات',
    'toolsIntro': 'كل رقم يُحسب على هذا الهاتف مما تكتبه.',
    'libraryIntro': 'مواد مرجعية وقوائم وقوالب تعمل دون إنترنت.',
    'storedOnPhone': 'محفوظ على هذا الهاتف فقط. بلا حساب وبلا رفع.',
    'proBenefit1': 'سجلات بلا حد',
    'proBenefit2': 'تصدير PDF وCSV',
    'proBenefit3': 'بلا إعلانات',
    'intro1Title': 'كل شيء في مكان واحد',
    'intro1Body': 'إضافة السجل تستغرق خمس عشرة ثانية وتعمل بلا اتصال.',
    'intro2Title': 'اعرف ما هو قادم',
    'intro2Body': 'التواريخ والمجاميع والتذكيرات تُحسب لك وأنت تضيف السجلات.',
    'intro3Title': 'مكتبة تبقى مفيدة',
    'intro3Body': 'قوائم وأدلة مكتوبة للعمل نفسه، بالعربية والإنجليزية.',

  },
};


/// The noun alone, for a phrase that already carries its own number: "3 جلسات
/// في اليوم", "9 من 36 خطوة". Arabic agrees with the number and the rule is not
/// the English one - 1 takes the singular, 2 the dual, 3 to 10 the plural, 11
/// and up the singular again - so a phrase built by concatenation is wrong for
/// some number. After من the dual is genitive, so the caller passes جلستان only
/// where the number is not preceded by a preposition.
String arUnit(
  int n, {
  required String one,
  required String two,
  required String few,
  required String many,
}) {
  final count = n.abs();
  if (count == 1) return one;
  if (count == 2) return two;
  if (count >= 3 && count <= 10) return few;
  return many;
}

String countedNoun(bool arabic, String key, int n) =>
    (arabic ? _baseAr : _baseEn).tn(key, n);

final L _baseEn = L('en', baseStrings['en']!);
final L _baseAr = L('ar', baseStrings['ar']!);
