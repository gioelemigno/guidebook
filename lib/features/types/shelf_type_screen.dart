import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import '../shelf/shelf_screen.dart';
import 'type_form_screen.dart';
import 'type_sections.dart';

/// One shelf type (boards `ShelfType`, `ShelfTypeSoftware`, `ShelfTypeReorder`,
/// `UpdateShelves`). Every change is written to the global type at once. When
/// the person leaves, and shelves use the type, the app asks once
/// "Update N bookshelves?" and then writes `type.yaml` into each.
class ShelfTypeScreen extends StatefulWidget {
  const ShelfTypeScreen({super.key, required this.typeName});
  final String typeName;

  @override
  State<ShelfTypeScreen> createState() => _State();
}

class _State extends State<ShelfTypeScreen> {
  ShelfType? _type;
  List<ShelfSummary> _users = const [];
  bool _changed = false;

  /// Step fields renamed in this visit (old -> new), applied to the books on "Update".
  final Map<String, String> _renames = {};

  AppServices get _s => AppScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_type == null) _load();
  }

  Future<void> _load() async {
    final t = await _s.types.find(widget.typeName);
    final users = await _s.types.usedBy(widget.typeName);
    if (!mounted) return;
    if (t == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _type = t;
      _users = users;
    });
  }

  Future<void> _change(ShelfType t) async {
    await _s.types.save(t);
    if (!mounted) return;
    setState(() {
      _type = t;
      _changed = true;
    });
  }

  /// Asks "Update N bookshelves?" when something changed, then leaves.
  Future<void> _leave() async {
    if (_changed && _users.isNotEmpty) {
      final n = _users.length;
      final yes = await showConfirmDialog(
        context,
        title: 'Update $n ${n == 1 ? 'bookshelf' : 'bookshelves'}?',
        message: 'Books already in ${n == 1 ? 'it' : 'them'} keep their details.'
            '${_renames.isEmpty ? '' : ' Step fields you renamed are renamed in their steps too.'}',
        cancelLabel: 'Not now',
        confirmLabel: 'Update',
        destructive: false,
      );
      if (yes) await _s.types.updateShelves(_type!, renamedStepFields: {..._renames});
    }
    _renames.clear();
    if (mounted) {
      setState(() => _changed = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  /// Remembers a step field rename; a chain A->B->C counts as A->C and a way back drops it.
  void _renamed(String from, String to) {
    final origin = _renames.entries.where((e) => e.value == from).map((e) => e.key).firstOrNull ?? from;
    _renames.removeWhere((_, v) => v == from);
    if (origin != to) _renames[origin] = to;
  }

  Future<void> _delete() async {
    final t = _type!;
    final n = _users.length;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete the shelf type “${t.name}”?',
      message: n == 0
          ? 'This can\'t be undone.'
          : '$n ${n == 1 ? 'bookshelf keeps' : 'bookshelves keep'} their copy of it and still work. This can\'t be undone.',
    );
    if (!ok) return;
    await _s.types.delete(t.name);
    if (mounted) {
      setState(() => _changed = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  /// "Export type": writes `<name>.type.yaml` into a folder the person picks.
  Future<void> _export() async {
    final dest = await _s.folders.pickFolder(startAt: 'Documents');
    if (dest == null || !mounted) return;
    final t = _type!;
    try {
      final out = _s.storageFactory(dest.uri);
      var name = TypeLibrary.fileName(t);
      for (var i = 2; await out.exists(name); i++) {
        name = '${t.name} ($i).type.yaml';
      }
      await out.writeBytes(name, TypeLibrary.fileBytes(t));
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Exported as $name in ${dest.name}.'), backgroundColor: GbColors.card2, behavior: SnackBarBehavior.floating));
      }
    } catch (_) {
      if (mounted) await showNoticeDialog(context, title: "The type wasn't exported", message: 'Check that the folder can be written to and try again.');
    }
  }

  Future<void> _duplicate() async {
    final made = await Navigator.of(context).push<ShelfType>(MaterialPageRoute(builder: (_) => TypeFormScreen(copyOf: _type)));
    if (made != null && mounted) await _leave();
  }

  @override
  Widget build(BuildContext context) {
    final t = _type;
    if (t == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final look = ShelfLook.of(t);
    return look.scope(Builder(builder: (context) {
      return PopScope(
        canPop: !_changed,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              PageTopBar(
                title: t.name,
                context_: 'Shelf type · template for your bookshelves',
                actions: [
                  GbIconButton(icon: Icons.delete_outline_rounded, label: 'Delete', color: GbColors.danger, filled: false, onPressed: _delete),
                ],
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                  FieldsSection(typeName: t.name, accent: t.accent, fields: t.fields, onChanged: (v) => _change(_with(t, fields: v))),
                  ChaptersSection(typeName: t.name, accent: t.accent, chapters: t.chapters, onChanged: (v) => _change(_with(t, chapters: v))),
                  StepFieldsSection(
                      typeName: t.name,
                      accent: t.accent,
                      fields: t.stepFields,
                      chapterNames: [for (final c in t.chapters) c.name],
                      onChanged: (v) => _change(_with(t, stepFields: v)),
                      onRenamed: _renamed),
                  const FormLabel('Look'),
                  _LookPicker(type: t, onChanged: (accent, icon) => _change(_with(t, accent: accent, icon: icon))),
                  const FormLabel('Used by'),
                  if (_users.isEmpty)
                    const Text('No bookshelf uses this type yet.', style: GbText.rowSub)
                  else
                    for (final u in _users) ...[
                      NavRow(
                        icon: Icons.local_library_outlined,
                        title: u.ref.name,
                        subtitle: _usedLine(u),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScreen(ref: u.ref))),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                  const InfoNote(
                    text: 'Each shelf keeps a copy of its type in .guidebook/type.yaml, so it stays complete when shared. When you save changes here, the app offers to update the shelves above.',
                  ),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    QuietLink(label: 'Duplicate type', onPressed: _duplicate),
                    const SizedBox(width: 24),
                    QuietLink(label: 'Export type', onPressed: _export),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );
    }));
  }

  static String _usedLine(ShelfSummary s) {
    final nb = s.bookCount, nh = s.handbookCount;
    final parts = [
      if (nb > 0) '$nb ${nb == 1 ? 'book' : 'books'}',
      if (nh > 0) '$nh ${nh == 1 ? 'handbook' : 'handbooks'}',
    ];
    return parts.isEmpty ? 'Bookshelf · no books yet' : 'Bookshelf · ${parts.join(' · ')}';
  }

  static ShelfType _with(ShelfType t,
          {String? accent, String? icon, List<FieldDef>? fields, List<StandardChapter>? chapters, List<StepFieldDef>? stepFields}) =>
      t.copyWith(accent: accent, icon: icon, fields: fields, chapters: chapters, stepFields: stepFields);
}

/// Colour circles and icon squares ("LOOK" of the type editor).
class _LookPicker extends StatelessWidget {
  const _LookPicker({required this.type, required this.onChanged});
  final ShelfType type;
  final void Function(String accent, String icon) onChanged;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 14, runSpacing: 10, children: [
          for (final name in ShelfLook.accents)
            Semantics(
              button: true,
              selected: type.accent == name,
              label: 'Colour $name',
              child: GestureDetector(
                onTap: () => onChanged(name, type.icon),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ShelfLook.accentFor(name).main,
                    border: type.accent == name ? Border.all(color: GbColors.text, width: 3) : null,
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final name in ShelfLook.icons)
            Semantics(
              button: true,
              selected: type.icon == name,
              label: 'Icon $name',
              child: GestureDetector(
                onTap: () => onChanged(type.accent, name),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: type.icon == name ? a.tint : GbColors.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: type.icon == name ? Border.all(color: a.main, width: 1.5) : null,
                  ),
                  child: Icon(ShelfLook.iconFor(name), size: 22, color: type.icon == name ? a.main : GbColors.muted),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}
