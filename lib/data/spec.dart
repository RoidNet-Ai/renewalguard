/// The app's identity and its content, read from two JSON assets. The code is
/// the same engine for every app in the family; what makes an app is this
/// file's data, not a fork of the widgets.
library;

String _s(Map<String, dynamic> m, String key, [String fallback = '']) {
  final v = m[key];
  return v is String ? v : fallback;
}

int _i(Map<String, dynamic> m, String key, [int fallback = 0]) {
  final v = m[key];
  if (v is int) return v;
  if (v is num) return v.toInt();
  return fallback;
}

bool _b(Map<String, dynamic> m, String key, [bool fallback = false]) {
  final v = m[key];
  return v is bool ? v : fallback;
}

List<Map<String, dynamic>> _list(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is List) {
    return v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }
  return const [];
}

class OptionSpec {
  OptionSpec(this.id, this.en, this.ar);
  final String id;
  final String en;
  final String ar;
  String label(bool arabic) => arabic ? ar : en;

  factory OptionSpec.fromJson(Map<String, dynamic> m) => OptionSpec(
        _s(m, 'id'),
        _s(m, 'en'),
        _s(m, 'ar'),
      );
}

class FieldSpec {
  FieldSpec({
    required this.id,
    required this.type,
    required this.labelEn,
    required this.labelAr,
    required this.required,
    required this.options,
    required this.hintEn,
    required this.hintAr,
    required this.unitEn,
    required this.unitAr,
  });

  final String id;
  final String type;
  final String labelEn;
  final String labelAr;
  final bool required;
  final List<OptionSpec> options;
  final String hintEn;
  final String hintAr;
  final String unitEn;
  final String unitAr;

  String label(bool arabic) => arabic ? labelAr : labelEn;
  String hint(bool arabic) => arabic ? hintAr : hintEn;
  String unit(bool arabic) => arabic ? unitAr : unitEn;

  bool get isMoney => type == 'money';
  bool get isNumber => type == 'number' || type == 'money';
  bool get isDate => type == 'date';
  bool get isChoice => type == 'choice';
  bool get isBool => type == 'bool';
  bool get isPhoto => type == 'photo';

  factory FieldSpec.fromJson(Map<String, dynamic> m) => FieldSpec(
        id: _s(m, 'id'),
        type: _s(m, 'type', 'text'),
        labelEn: _s(m, 'labelEn'),
        labelAr: _s(m, 'labelAr'),
        required: _b(m, 'required'),
        options: _list(m, 'options').map(OptionSpec.fromJson).toList(),
        hintEn: _s(m, 'hintEn'),
        hintAr: _s(m, 'hintAr'),
        unitEn: _s(m, 'unitEn'),
        unitAr: _s(m, 'unitAr'),
      );
}

class ToolInput {
  ToolInput({
    required this.id,
    required this.labelEn,
    required this.labelAr,
    required this.type,
    required this.options,
  });
  final String id;
  final String labelEn;
  final String labelAr;
  final String type;
  final List<OptionSpec> options;
  String label(bool arabic) => arabic ? labelAr : labelEn;

  factory ToolInput.fromJson(Map<String, dynamic> m) => ToolInput(
        id: _s(m, 'id'),
        labelEn: _s(m, 'labelEn'),
        labelAr: _s(m, 'labelAr'),
        type: _s(m, 'type', 'number'),
        options: _list(m, 'options').map(OptionSpec.fromJson).toList(),
      );
}

class ToolSpec {
  ToolSpec({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
    required this.inputs,
    required this.formula,
    required this.resultLabelEn,
    required this.resultLabelAr,
    required this.unit,
    required this.noteEn,
    required this.noteAr,
    required this.factor,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
  final List<ToolInput> inputs;

  /// One of: sum, multiply, percent, perUnit, daysBetween, divide, monthly.
  final String formula;
  final String resultLabelEn;
  final String resultLabelAr;

  /// money, number or days.
  final String unit;
  final String noteEn;
  final String noteAr;
  final double factor;

  String title(bool arabic) => arabic ? titleAr : titleEn;
  String body(bool arabic) => arabic ? bodyAr : bodyEn;
  String resultLabel(bool arabic) => arabic ? resultLabelAr : resultLabelEn;
  String note(bool arabic) => arabic ? noteAr : noteEn;

  factory ToolSpec.fromJson(Map<String, dynamic> m) => ToolSpec(
        id: _s(m, 'id'),
        titleEn: _s(m, 'titleEn'),
        titleAr: _s(m, 'titleAr'),
        bodyEn: _s(m, 'bodyEn'),
        bodyAr: _s(m, 'bodyAr'),
        inputs: _list(m, 'inputs').map(ToolInput.fromJson).toList(),
        formula: _s(m, 'formula', 'sum'),
        resultLabelEn: _s(m, 'resultLabelEn'),
        resultLabelAr: _s(m, 'resultLabelAr'),
        unit: _s(m, 'unit', 'number'),
        noteEn: _s(m, 'noteEn'),
        noteAr: _s(m, 'noteAr'),
        factor: (m['factor'] is num) ? (m['factor'] as num).toDouble() : 1,
      );
}

class RecordSpec {
  RecordSpec({
    required this.oneEn,
    required this.oneAr,
    required this.manyEn,
    required this.manyAr,
    required this.titleField,
    required this.amountField,
    required this.dateField,
    required this.groupField,
    required this.doneField,
    this.commitField = '',
  });

  final String oneEn;
  final String oneAr;
  final String manyEn;
  final String manyAr;
  final String titleField;
  final String amountField;
  final String dateField;
  final String groupField;

  /// The boolean field that means "this one is finished", so a paid rent
  /// payment is not counted as overdue.
  final String doneField;

  /// The boolean field that means "this one counts". A change order that has
  /// not been approved is real money but it is not committed money, and a
  /// ledger that folds it into the total breaks its own promise. Empty means
  /// every row counts.
  final String commitField;

  String one(bool arabic) => arabic ? oneAr : oneEn;
  String many(bool arabic) => arabic ? manyAr : manyEn;

  factory RecordSpec.fromJson(Map<String, dynamic> m) => RecordSpec(
        oneEn: _s(m, 'oneEn', 'Entry'),
        oneAr: _s(m, 'oneAr', 'سجل'),
        manyEn: _s(m, 'manyEn', 'Entries'),
        manyAr: _s(m, 'manyAr', 'سجلات'),
        titleField: _s(m, 'titleField', 'title'),
        amountField: _s(m, 'amountField', 'amount'),
        dateField: _s(m, 'dateField', 'date'),
        groupField: _s(m, 'groupField', 'group'),
        doneField: _s(m, 'doneField', 'done'),
      );
}

class TaskSpec {
  TaskSpec(this.id, this.en, this.ar);
  final String id;
  final String en;
  final String ar;
  String label(bool arabic) => arabic ? ar : en;

  factory TaskSpec.fromJson(Map<String, dynamic> m) =>
      TaskSpec(_s(m, 'id'), _s(m, 'en'), _s(m, 'ar'));
}

class ItemSpec {
  ItemSpec({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
    required this.tasks,
  });
  final String id;
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
  final List<TaskSpec> tasks;

  String title(bool arabic) => arabic ? titleAr : titleEn;
  String body(bool arabic) => arabic ? bodyAr : bodyEn;

  factory ItemSpec.fromJson(Map<String, dynamic> m) => ItemSpec(
        id: _s(m, 'id'),
        titleEn: _s(m, 'titleEn'),
        titleAr: _s(m, 'titleAr'),
        bodyEn: _s(m, 'bodyEn'),
        bodyAr: _s(m, 'bodyAr'),
        tasks: _list(m, 'tasks').map(TaskSpec.fromJson).toList(),
      );
}

class ChapterSpec {
  ChapterSpec({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.subtitleEn,
    required this.subtitleAr,
    required this.items,
  });
  final String id;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final List<ItemSpec> items;

  String title(bool arabic) => arabic ? titleAr : titleEn;
  String subtitle(bool arabic) => arabic ? subtitleAr : subtitleEn;

  int get taskCount => items.fold(0, (sum, item) => sum + item.tasks.length);

  factory ChapterSpec.fromJson(Map<String, dynamic> m) => ChapterSpec(
        id: _s(m, 'id'),
        titleEn: _s(m, 'titleEn'),
        titleAr: _s(m, 'titleAr'),
        subtitleEn: _s(m, 'subtitleEn'),
        subtitleAr: _s(m, 'subtitleAr'),
        items: _list(m, 'items').map(ItemSpec.fromJson).toList(),
      );
}

class ContentPack {
  ContentPack(this.chapters);
  final List<ChapterSpec> chapters;

  int get itemCount => chapters.fold(0, (sum, c) => sum + c.items.length);
  int get taskCount => chapters.fold(0, (sum, c) => sum + c.taskCount);

  factory ContentPack.fromJson(Map<String, dynamic> m) =>
      ContentPack(_list(m, 'chapters').map(ChapterSpec.fromJson).toList());
}

class AppSpec {
  AppSpec({
    required this.id,
    required this.package,
    required this.nameEn,
    required this.nameAr,
    required this.taglineEn,
    required this.taglineAr,
    required this.motif,
    required this.homeVariant,
    required this.defaultCurrency,
    required this.freeLimit,
    required this.palettePaper,
    required this.paletteInk,
    required this.palettePrimary,
    required this.paletteAccent,
    required this.record,
    required this.fields,
    required this.tools,
    required this.strings,
    required this.nav,
    required this.signatureIcon,
    this.example = const [],
    this.profile,
  });

  final String id;
  final String package;
  final String nameEn;
  final String nameAr;
  final String taglineEn;
  final String taglineAr;
  final String motif;
  final String homeVariant;
  final String defaultCurrency;
  final int freeLimit;
  final String palettePaper;
  final String paletteInk;
  final String palettePrimary;
  final String paletteAccent;
  final RecordSpec record;
  final List<FieldSpec> fields;
  final List<ToolSpec> tools;
  final Map<String, Map<String, String>> strings;

  /// The tabs this app actually has, in order. An app with a signature screen
  /// puts 'signature' where that screen belongs, and drops a tab it does not
  /// need, so the shape of the navigation follows the job.
  final List<String> nav;

  /// The records a new person finds already on the screen the first time they
  /// open the app: the worked example the app is explaining itself with. Kept
  /// small enough to fit one screen, because a first run that starts half
  /// scrolled is a worse first run.
  final List<Map<String, dynamic>> example;

  /// Which mark the signature tab carries.
  final String signatureIcon;

  /// The facts that belong to the thing the app is about rather than to one
  /// entry: the child's school and doctor, the flat's boiler, the pet's vet.
  /// Optional, because an app that has no such facts should not show a page
  /// for them.
  final ProfileSpec? profile;

  String name(bool arabic) => arabic ? nameAr : nameEn;
  String tagline(bool arabic) => arabic ? taglineAr : taglineEn;

  FieldSpec? field(String id) {
    for (final f in fields) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// The words for a value stored in a choice field: storage keeps the option
  /// id, the screen gets the label. A value the field has no option for comes
  /// back empty rather than as itself, so no renderer can print an id; a field
  /// that is not a choice keeps whatever the person typed.
  String choiceText(String fieldId, String value, bool arabic) {
    final raw = value.trim();
    final field = this.field(fieldId);
    if (field == null || !field.isChoice) return raw;
    for (final option in field.options) {
      if (option.id == raw) return option.label(arabic);
    }
    return '';
  }

  factory AppSpec.fromJson(Map<String, dynamic> m) {
    final palette = (m['palette'] is Map)
        ? (m['palette'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final strings = <String, Map<String, String>>{};
    final rawStrings = m['strings'];
    if (rawStrings is Map) {
      rawStrings.forEach((key, value) {
        if (value is Map) {
          strings[key.toString()] = value.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
      });
    }
    return AppSpec(
      id: _s(m, 'id'),
      package: _s(m, 'package'),
      nameEn: _s(m, 'nameEn'),
      nameAr: _s(m, 'nameAr'),
      taglineEn: _s(m, 'taglineEn'),
      taglineAr: _s(m, 'taglineAr'),
      motif: _s(m, 'motif', 'home'),
      homeVariant: _s(m, 'homeVariant', 'hero'),
      defaultCurrency: _s(m, 'defaultCurrency', 'USD'),
      freeLimit: _i(m, 'freeLimit', 10),
      palettePaper: _s(palette, 'paper', '#F6F3EC'),
      paletteInk: _s(palette, 'ink', '#1A1712'),
      palettePrimary: _s(palette, 'primary', '#12564A'),
      paletteAccent: _s(palette, 'accent', '#C0872B'),
      record: RecordSpec.fromJson(
        (m['record'] is Map)
            ? (m['record'] as Map).cast<String, dynamic>()
            : <String, dynamic>{},
      ),
      profile: (m['profile'] is Map)
          ? ProfileSpec.fromJson((m['profile'] as Map).cast<String, dynamic>())
          : null,
      fields: _list(m, 'fields').map(FieldSpec.fromJson).toList(),
      tools: _list(m, 'tools').map(ToolSpec.fromJson).toList(),
      strings: strings,
      example: (m['example'] is List)
          ? [
              for (final row in (m['example'] as List))
                if (row is Map) row.map((k, v) => MapEntry(k.toString(), v)),
            ]
          : const [],
      nav: (m['nav'] is List)
          ? (m['nav'] as List).map((e) => e.toString()).toList()
          : const ['home', 'records', 'library', 'tools', 'settings'],
      signatureIcon: _s(m, 'signatureIcon', 'grid'),
    );
  }
}

/// A fact about the person or thing the app is for - the child's school, the
/// pet's vet, the flat's boiler - rather than an entry in the timeline. It is
/// stored once and read at 2am, which is the whole point: an entry is a
/// moment, this is the answer.
class ProfileFieldSpec {
  ProfileFieldSpec({
    required this.id,
    required this.labelEn,
    required this.labelAr,
    required this.hintEn,
    required this.hintAr,
    required this.type,
  });
  final String id;
  final String labelEn;
  final String labelAr;
  final String hintEn;
  final String hintAr;
  final String type;

  String label(bool arabic) => arabic ? labelAr : labelEn;
  String hint(bool arabic) => arabic ? hintAr : hintEn;
  bool get isDate => type == 'date';
  bool get isLong => type == 'long';

  factory ProfileFieldSpec.fromJson(Map<String, dynamic> m) => ProfileFieldSpec(
        id: _s(m, 'id'),
        labelEn: _s(m, 'labelEn'),
        labelAr: _s(m, 'labelAr'),
        hintEn: _s(m, 'hintEn'),
        hintAr: _s(m, 'hintAr'),
        type: _s(m, 'type', 'text'),
      );
}

class ProfileGroupSpec {
  ProfileGroupSpec({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.fields,
  });
  final String id;
  final String titleEn;
  final String titleAr;
  final List<ProfileFieldSpec> fields;

  String title(bool arabic) => arabic ? titleAr : titleEn;

  factory ProfileGroupSpec.fromJson(Map<String, dynamic> m) => ProfileGroupSpec(
        id: _s(m, 'id'),
        titleEn: _s(m, 'titleEn'),
        titleAr: _s(m, 'titleAr'),
        fields: _list(m, 'fields').map(ProfileFieldSpec.fromJson).toList(),
      );
}

class ProfileSpec {
  ProfileSpec({
    required this.titleEn,
    required this.titleAr,
    required this.introEn,
    required this.introAr,
    required this.groups,
  });
  final String titleEn;
  final String titleAr;
  final String introEn;
  final String introAr;
  final List<ProfileGroupSpec> groups;

  String title(bool arabic) => arabic ? titleAr : titleEn;
  String intro(bool arabic) => arabic ? introAr : introEn;
  List<ProfileFieldSpec> get fields => [for (final g in groups) ...g.fields];

  factory ProfileSpec.fromJson(Map<String, dynamic> m) => ProfileSpec(
        titleEn: _s(m, 'titleEn'),
        titleAr: _s(m, 'titleAr'),
        introEn: _s(m, 'introEn'),
        introAr: _s(m, 'introAr'),
        groups: _list(m, 'groups').map(ProfileGroupSpec.fromJson).toList(),
      );
}
