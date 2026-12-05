import 'package:meta/meta.dart';

enum FieldType { text, number, choice }

@immutable
class FieldDef {
  const FieldDef({
    required this.name,
    this.description = '',
    this.type = FieldType.text,
    this.options = const [],
  });
  final String name;
  final String description;
  final FieldType type;

  /// Only for [FieldType.choice].
  final List<String> options;

  @override
  bool operator ==(Object other) =>
      other is FieldDef &&
      other.name == name &&
      other.description == description &&
      other.type == type &&
      _listEq(other.options, options);
  @override
  int get hashCode => Object.hash(name, description, type, Object.hashAll(options));
}

/// A field of a step (and substep): shown only when filled in. Defined in the
/// shelf type; [chapters] limits it to some standard chapters (empty = every
/// chapter). Stored in the step as a `Field | Value` table (FORMAT.md section 4).
@immutable
class StepFieldDef {
  const StepFieldDef({
    required this.name,
    this.description = '',
    this.type = FieldType.text,
    this.options = const [],
    this.unit = '',
    this.chapters = const [],
  });
  final String name;
  final String description;
  final FieldType type;

  /// Only for [FieldType.choice].
  final List<String> options;

  /// Only for [FieldType.number]: shown next to the number, for example `N·m`.
  final String unit;

  /// Names of the standard chapters that offer this field; empty = all.
  final List<String> chapters;

  bool appliesTo(String chapter) => chapters.isEmpty || chapters.contains(chapter);

  StepFieldDef copyWith({
    String? name,
    String? description,
    FieldType? type,
    List<String>? options,
    String? unit,
    List<String>? chapters,
  }) =>
      StepFieldDef(
        name: name ?? this.name,
        description: description ?? this.description,
        type: type ?? this.type,
        options: options ?? this.options,
        unit: unit ?? this.unit,
        chapters: chapters ?? this.chapters,
      );

  @override
  bool operator ==(Object other) =>
      other is StepFieldDef &&
      other.name == name &&
      other.description == description &&
      other.type == type &&
      other.unit == unit &&
      _listEq(other.options, options) &&
      _listEq(other.chapters, chapters);
  @override
  int get hashCode => Object.hash(name, description, type, unit, Object.hashAll(options), Object.hashAll(chapters));
}

@immutable
class StandardChapter {
  const StandardChapter({required this.name, this.description = ''});
  final String name;
  final String description;

  @override
  bool operator ==(Object other) =>
      other is StandardChapter && other.name == name && other.description == description;
  @override
  int get hashCode => Object.hash(name, description);
}

/// A shelf type: global template kept as a copy in `.guidebook/type.yaml`
/// of every shelf that uses it (FORMAT.md section 6).
@immutable
class ShelfType {
  const ShelfType({
    required this.name,
    this.accent = 'green',
    this.icon = 'chip',
    this.fields = const [],
    this.chapters = const [],
    this.stepFields = const [],
  });
  final String name;

  /// `green`, `brass`, `blue`... mapped to colours by the UI.
  final String accent;
  final String icon;
  final List<FieldDef> fields;
  final List<StandardChapter> chapters;

  /// Fields every step may fill in (see [StepFieldDef]).
  final List<StepFieldDef> stepFields;

  ShelfType copyWith({
    String? name,
    String? accent,
    String? icon,
    List<FieldDef>? fields,
    List<StandardChapter>? chapters,
    List<StepFieldDef>? stepFields,
  }) =>
      ShelfType(
        name: name ?? this.name,
        accent: accent ?? this.accent,
        icon: icon ?? this.icon,
        fields: fields ?? this.fields,
        chapters: chapters ?? this.chapters,
        stepFields: stepFields ?? this.stepFields,
      );

  /// The step fields offered in the chapter called [chapter].
  List<StepFieldDef> stepFieldsFor(String chapter) => [for (final f in stepFields) if (f.appliesTo(chapter)) f];

  /// A shelf opened without `.guidebook` and with the "No details" choice.
  static const none = ShelfType(name: 'No details');

  @override
  bool operator ==(Object other) =>
      other is ShelfType &&
      other.name == name &&
      other.accent == accent &&
      other.icon == icon &&
      _listEq(other.fields, fields) &&
      _listEq(other.chapters, chapters) &&
      _listEq(other.stepFields, stepFields);
  @override
  int get hashCode =>
      Object.hash(name, accent, icon, Object.hashAll(fields), Object.hashAll(chapters), Object.hashAll(stepFields));
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
