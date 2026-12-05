import 'package:yaml/yaml.dart';

import '../model/shelf_type.dart';
import 'format_problem.dart';
import 'front_matter.dart';

/// `.guidebook/type.yaml` reader/writer (FORMAT.md section 6). The same text
/// is the export file `<name>.type.yaml`.
class TypeCodec {
  TypeCodec._();

  static ShelfType parse(String text, {required String file}) {
    final YamlNode root;
    try {
      root = loadYamlNode(text.replaceAll('\r\n', '\n'));
    } on YamlException catch (e) {
      throw FormatProblem(file: file, line: (e.span?.start.line ?? 0) + 1, message: e.message);
    }
    if (root is! YamlMap) {
      throw FormatProblem(file: file, line: 1, message: 'Expected a shelf type (name, fields, chapters)');
    }
    String? str(YamlNode? n) => n is YamlScalar && n.value != null ? YamlText.text(n) : null;
    final name = str(root.nodes['name']);
    if (name == null || name.trim().isEmpty) {
      throw FormatProblem(file: file, message: 'The shelf type has no name');
    }
    final fields = <FieldDef>[];
    final fl = root.nodes['fields'];
    if (fl is YamlList) {
      for (final n in fl.nodes) {
        if (n is! YamlMap) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'A field must have name, description and type');
        }
        final fname = str(n.nodes['name']);
        if (fname == null) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'A field has no name');
        }
        final t = str(n.nodes['type']) ?? 'text';
        final type = FieldType.values.where((v) => v.name == t);
        if (type.isEmpty) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'Unknown field type "$t" (use text, number or choice)');
        }
        final opts = n.nodes['options'];
        fields.add(FieldDef(
          name: fname,
          description: str(n.nodes['description']) ?? '',
          type: type.first,
          options: type.first == FieldType.choice && opts is YamlList
              ? [for (final o in opts.nodes) YamlText.text(o)]
              : const [],
        ));
      }
    }
    final chapters = <StandardChapter>[];
    final cl = root.nodes['chapters'];
    if (cl is YamlList) {
      for (final n in cl.nodes) {
        if (n is! YamlMap || str(n.nodes['name']) == null) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'A standard chapter needs a name');
        }
        chapters.add(StandardChapter(
            name: str(n.nodes['name'])!, description: str(n.nodes['description']) ?? ''));
      }
    }
    final stepFields = <StepFieldDef>[];
    final sl = root.nodes['step_fields'];
    if (sl is YamlList) {
      for (final n in sl.nodes) {
        if (n is! YamlMap) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'A step field must have name, description and type');
        }
        final fname = str(n.nodes['name']);
        if (fname == null) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'A step field has no name');
        }
        final t = str(n.nodes['type']) ?? 'text';
        final type = FieldType.values.where((v) => v.name == t);
        if (type.isEmpty) {
          throw FormatProblem(file: file, line: n.span.start.line + 1, message: 'Unknown field type "$t" (use text, number or choice)');
        }
        final opts = n.nodes['options'];
        final chs = n.nodes['chapters'];
        stepFields.add(StepFieldDef(
          name: fname,
          description: str(n.nodes['description']) ?? '',
          type: type.first,
          options: type.first == FieldType.choice && opts is YamlList ? [for (final o in opts.nodes) YamlText.text(o)] : const [],
          unit: type.first == FieldType.number ? (str(n.nodes['unit']) ?? '') : '',
          chapters: chs is YamlList ? [for (final c in chs.nodes) YamlText.text(c)] : const [],
        ));
      }
    }
    return ShelfType(
      name: name,
      accent: str(root.nodes['accent']) ?? 'green',
      icon: str(root.nodes['icon']) ?? 'chip',
      fields: fields,
      chapters: chapters,
      stepFields: stepFields,
    );
  }

  static String write(ShelfType t) {
    String q(String s) => YamlText.scalar(s, allowNumber: false);
    final b = StringBuffer()
      ..writeln('name: ${q(t.name)}')
      ..writeln('accent: ${q(t.accent)}')
      ..writeln('icon: ${q(t.icon)}');
    if (t.fields.isEmpty) {
      b.writeln('fields: []');
    } else {
      b.writeln('fields:');
      for (final f in t.fields) {
        b.writeln('  - name: ${q(f.name)}');
        if (f.description.isNotEmpty) b.writeln('    description: ${q(f.description)}');
        b.writeln('    type: ${f.type.name}');
        if (f.type == FieldType.choice) {
          b.writeln('    options: [${f.options.map(q).join(', ')}]');
        }
      }
    }
    if (t.chapters.isEmpty) {
      b.writeln('chapters: []');
    } else {
      b.writeln('chapters:');
      for (final c in t.chapters) {
        b.writeln('  - name: ${q(c.name)}');
        if (c.description.isNotEmpty) b.writeln('    description: ${q(c.description)}');
      }
    }
    // Written only when there are step fields, so older files stay as they are.
    if (t.stepFields.isNotEmpty) {
      b.writeln('step_fields:');
      for (final f in t.stepFields) {
        b.writeln('  - name: ${q(f.name)}');
        if (f.description.isNotEmpty) b.writeln('    description: ${q(f.description)}');
        b.writeln('    type: ${f.type.name}');
        if (f.type == FieldType.choice) b.writeln('    options: [${f.options.map(q).join(', ')}]');
        if (f.type == FieldType.number && f.unit.isNotEmpty) b.writeln('    unit: ${q(f.unit)}');
        if (f.chapters.isNotEmpty) b.writeln('    chapters: [${f.chapters.map(q).join(', ')}]');
      }
    }
    return b.toString();
  }
}
