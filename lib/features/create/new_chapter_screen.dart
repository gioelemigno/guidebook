import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'create_widgets.dart';

/// New chapter (boards `NewChapter`, `NewChapterError`). Pops the chapter name.
class NewChapterScreen extends StatefulWidget {
  const NewChapterScreen({super.key, required this.repo, required this.book, required this.number, required this.look});
  final ShelfRepository repo;
  final String book;

  /// Position the chapter will have ("Chapter 1").
  final int number;
  final ShelfLook look;

  @override
  State<NewChapterScreen> createState() => _State();
}

class _State extends State<NewChapterScreen> {
  final _name = TextEditingController();
  final _intro = TextEditingController();
  bool _dirty = false;
  bool _saving = false;
  NameProblem? _problem;

  @override
  void dispose() {
    _name.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final existing = await widget.repo.chapterNames(widget.book);
    final problem = Names.validate(_name.text, existing: existing);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() => _saving = true);
    final name = _name.text.trim();
    try {
      await widget.repo.createChapter(widget.book, name, chapter: Chapter(intro: _intro.text.trim()));
      if (mounted) Navigator.of(context).pop(name);
    } on NameException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _problem = e.problem;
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
    final file = _name.text.trim().isEmpty ? '…' : '${_name.text.trim()}.md';
    return widget.look.scope(Builder(builder: (context) {
      return CreateFormPage(
        title: 'New chapter',
        context_: '${widget.book} · Chapter ${widget.number}',
        dirty: _dirty,
        saveLabel: 'Create chapter',
        onSave: _saving || _name.text.trim().isEmpty || (_problem != null && _problem!.kind != NameProblemKind.alreadyUsed) ? null : _create,
        children: [
          const SectionLabel('Title', top: 8),
          InlineNameField(
            label: 'Name',
            compact: true,
            controller: _name,
            error: _problem == null ? null : nameMessage(_problem!),
            onChanged: (_) => setState(() {
              _dirty = true;
              _problem = null;
            }),
          ),
          const SectionLabel('Introduction · optional'),
          GbTextField(
            controller: _intro,
            hint: 'Say what this chapter achieves. Markdown works here.',
            compact: true,
            minLines: 4,
            maxLines: 8,
            onChanged: (_) => setState(() => _dirty = true),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: GbColors.infoCard, borderRadius: BorderRadius.circular(16)),
            child: _problem?.kind == NameProblemKind.forbiddenCharacters || _problem?.kind == NameProblemKind.tooLong
                ? const Text(nameRule, style: GbText.rowSub)
                : Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontSize: 13.5), children: [
                    const TextSpan(text: 'Saved in the book folder as '),
                    TextSpan(text: file, style: GbText.mono.copyWith(fontSize: 13, color: GbColors.text)),
                  ])),
          ),
        ],
      );
    }));
  }
}
