import 'package:flutter/material.dart';

import '../../app/media_picker.dart';
import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'create_widgets.dart';

/// New book or New handbook (boards `NewBook`, `NewHandbook`, `NewBookError`).
/// Book or handbook is chosen here and never changes later. Pops the name of
/// the new folder.
class NewBookScreen extends StatefulWidget {
  const NewBookScreen({super.key, required this.repo, required this.shelfName, required this.type, required this.handbook});
  final ShelfRepository repo;
  final String shelfName;
  final ShelfType type;
  final bool handbook;

  @override
  State<NewBookScreen> createState() => _State();
}

class _State extends State<NewBookScreen> {
  final _name = TextEditingController();
  final _subtitle = TextEditingController();
  late final Map<String, TextEditingController> _details = {for (final f in widget.type.fields) f.name: TextEditingController()};
  PickedMedia? _cover;
  bool _standard = false;
  bool _dirty = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _subtitle.dispose();
    for (final c in _details.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() => setState(() {
        _dirty = true;
        _error = null;
      });

  Future<void> _create() async {
    final existing = (await widget.repo.listBooks()).map((b) => b.name);
    final problem = Names.validate(_name.text, existing: existing);
    if (problem != null) {
      setState(() => _error = nameMessage(problem, usedIn: widget.shelfName));
      return;
    }
    setState(() => _saving = true);
    final name = _name.text.trim();
    try {
      await widget.repo.createBook(
        name,
        handbook: widget.handbook,
        intro: widget.handbook ? _subtitle.text.trim() : '',
        details: widget.handbook
            ? const {}
            : {for (final e in _details.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
        cover: _cover?.bytes,
        coverExt: _cover?.ext ?? 'jpg',
        chapters: _standard && !widget.handbook ? widget.type.chapters : const [],
      );
      if (mounted) Navigator.of(context).pop(name);
    } on NameException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = nameMessage(e.problem, usedIn: widget.shelfName);
        });
      }
    } on FormatProblem catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        await showFileError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final handbook = widget.handbook;
    final look = ShelfLook.of(widget.type);
    final chapters = widget.type.chapters;
    return look.scope(Builder(builder: (context) {
      return CreateFormPage(
        title: handbook ? 'New handbook' : 'New book',
        context_: widget.shelfName,
        dirty: _dirty,
        saveLabel: handbook ? 'Create handbook' : 'Create book',
        onSave: _saving || _name.text.trim().isEmpty ? null : _create,
        children: [
          const SectionLabel('Title', top: 8),
          InlineNameField(label: 'Name', controller: _name, onChanged: (_) => _touch(), error: _error, compact: true),
          const SectionLabel('Cover photo'),
          CoverPicker(picked: _cover, onChanged: (m) => setState(() {
                _cover = m;
                _dirty = true;
              })),
          if (handbook) ...[
            const SectionLabel('Short description'),
            InlineNameField(label: 'Subtitle', controller: _subtitle, onChanged: (_) => _touch(), compact: true, highlight: false),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 10, 0, 0),
              child: Text('Shared by every book on this shelf. You add chapters and steps after creating it.', style: GbText.rowSub),
            ),
          ] else ...[
            if (widget.type.fields.isNotEmpty) ...[
              const SectionLabel('Details · from the shelf type'),
              for (final f in widget.type.fields) DetailInput(field: f, controller: _details[f.name]!, onChanged: _touch),
            ],
            if (chapters.isNotEmpty) ...[
              const SizedBox(height: 8),
              CheckRow(
                title: 'Add the standard chapters',
                subtitle: chapters.map((c) => c.name).join(', '),
                value: _standard,
                onChanged: (v) => setState(() {
                  _standard = v;
                  _dirty = true;
                }),
              ),
            ],
          ],
        ],
      );
    }));
  }
}
