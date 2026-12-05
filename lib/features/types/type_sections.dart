import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../data/data.dart';
import '../edit/form_widgets.dart';
import 'chapter_type_editor_screen.dart';
import 'field_editor_screen.dart';
import 'item_result.dart';

/// "BOOK DETAILS" list of a shelf type: drag to reorder, pencil to edit,
/// "Add a field". Used by the type editor and the new-type form; it only
/// reports the new list through [onChanged].
class FieldsSection extends StatelessWidget {
  const FieldsSection({super.key, required this.typeName, required this.accent, required this.fields, required this.onChanged});
  final String typeName;
  final String accent;
  final List<FieldDef> fields;
  final ValueChanged<List<FieldDef>> onChanged;

  Future<void> _edit(BuildContext context, int? index) async {
    final others = [for (var i = 0; i < fields.length; i++) if (i != index) fields[i].name];
    final r = await Navigator.of(context).push<ItemResult<FieldDef>>(MaterialPageRoute(
      builder: (_) => FieldEditorScreen(typeName: typeName, accent: accent, siblings: others, field: index == null ? null : fields[index]),
    ));
    if (r == null) return;
    final next = [...fields];
    if (r.deleted) {
      next.removeAt(index!);
    } else if (index == null) {
      next.add(r.value!);
    } else {
      next[index] = r.value!;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FormLabel('Book details', note: fields.length > 1 ? 'Hold and drag to reorder' : null),
        DragList(
          count: fields.length,
          keyOf: (i) => 'field:${fields[i].name}',
          onReorder: (from, to) {
            final next = [...fields];
            next.insert(to, next.removeAt(from));
            onChanged(next);
          },
          itemBuilder: (c, i) => EditRow(
              index: i, title: fields[i].name, subtitle: fields[i].description.isEmpty ? null : fields[i].description, onEdit: () => _edit(c, i)),
        ),
        DashedAddButton(label: 'Add a field', onPressed: () => _edit(context, null)),
      ]);
}

/// "STANDARD CHAPTERS" list of a shelf type; same behaviour as [FieldsSection].
class ChaptersSection extends StatelessWidget {
  const ChaptersSection({super.key, required this.typeName, required this.accent, required this.chapters, required this.onChanged});
  final String typeName;
  final String accent;
  final List<StandardChapter> chapters;
  final ValueChanged<List<StandardChapter>> onChanged;

  Future<void> _edit(BuildContext context, int? index) async {
    final others = [for (var i = 0; i < chapters.length; i++) if (i != index) chapters[i].name];
    final r = await Navigator.of(context).push<ItemResult<StandardChapter>>(MaterialPageRoute(
      builder: (_) => ChapterTypeEditorScreen(typeName: typeName, accent: accent, siblings: others, chapter: index == null ? null : chapters[index]),
    ));
    if (r == null) return;
    final next = [...chapters];
    if (r.deleted) {
      next.removeAt(index!);
    } else if (index == null) {
      next.add(r.value!);
    } else {
      next[index] = r.value!;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FormLabel('Standard chapters', note: chapters.length > 1 ? 'Hold and drag to reorder' : null),
        DragList(
          count: chapters.length,
          keyOf: (i) => 'chapter:${chapters[i].name}',
          onReorder: (from, to) {
            final next = [...chapters];
            next.insert(to, next.removeAt(from));
            onChanged(next);
          },
          itemBuilder: (c, i) => EditRow(
              index: i, title: chapters[i].name, subtitle: chapters[i].description.isEmpty ? null : chapters[i].description, onEdit: () => _edit(c, i)),
        ),
        DashedAddButton(label: 'Add a chapter', onPressed: () => _edit(context, null)),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 8, 0, 0),
          child: Text('New books offer these chapters as a starting point.', style: GbText.rowSub),
        ),
      ]);
}

/// "STEP FIELDS" list of a shelf type, after the standard chapters. A tag shows
/// only for fields limited to some chapters: the chapter name, or "N chapters".
class StepFieldsSection extends StatelessWidget {
  const StepFieldsSection({
    super.key,
    required this.typeName,
    required this.accent,
    required this.fields,
    required this.chapterNames,
    required this.onChanged,
    this.onRenamed,
  });
  final String typeName;
  final String accent;
  final List<StepFieldDef> fields;

  /// Names of the standard chapters (the choices of "Used in").
  final List<String> chapterNames;
  final ValueChanged<List<StepFieldDef>> onChanged;

  /// Told when an existing field gets another name (old, new).
  final void Function(String from, String to)? onRenamed;

  Future<void> _edit(BuildContext context, int? index) async {
    final others = [for (var i = 0; i < fields.length; i++) if (i != index) fields[i].name];
    final r = await Navigator.of(context).push<ItemResult<StepFieldDef>>(MaterialPageRoute(
      builder: (_) => FieldEditorScreen.step(
        typeName: typeName,
        accent: accent,
        siblings: others,
        chapterNames: chapterNames,
        stepField: index == null ? null : fields[index],
      ),
    ));
    if (r == null) return;
    final next = [...fields];
    if (r.deleted) {
      next.removeAt(index!);
    } else if (index == null) {
      next.add(r.value!);
    } else {
      if (r.value!.name != fields[index].name) onRenamed?.call(fields[index].name, r.value!.name);
      next[index] = r.value!;
    }
    onChanged(next);
  }

  static String? _tag(StepFieldDef f) => f.chapters.isEmpty ? null : (f.chapters.length == 1 ? f.chapters.first : '${f.chapters.length} chapters');

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FormLabel('Step fields', note: fields.length > 1 ? 'Hold and drag to reorder' : null),
        DragList(
          count: fields.length,
          keyOf: (i) => 'stepfield:${fields[i].name}',
          onReorder: (from, to) {
            final next = [...fields];
            next.insert(to, next.removeAt(from));
            onChanged(next);
          },
          itemBuilder: (c, i) {
            final tag = _tag(fields[i]);
            return Stack(alignment: Alignment.centerRight, children: [
              EditRow(
                  index: i,
                  title: fields[i].name,
                  subtitle: fields[i].description.isEmpty ? null : fields[i].description,
                  onEdit: () => _edit(c, i)),
              if (tag != null)
                Positioned(
                  right: 52,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: c.accent.tint, borderRadius: BorderRadius.circular(10)),
                      child: Text(tag, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.accent.main)),
                    ),
                  ),
                ),
            ]);
          },
        ),
        DashedAddButton(label: 'Add a field', onPressed: () => _edit(context, null)),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 8, 0, 0),
          child: Text('Each step of a book can fill these in. Only the filled ones are shown.', style: GbText.rowSub),
        ),
      ]);
}
