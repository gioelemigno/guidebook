import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_ctx.dart';
import 'edit_outcome.dart';
import 'edit_session.dart';
import 'form_widgets.dart';
import 'node_editor_screen.dart';

/// "Edit chapter" (boards `EditChapter`, `DeleteChapter`): name, introduction,
/// the steps with their order, add a step, delete the chapter. Pops an
/// [EditOutcome]: the caller reloads, follows a rename, or leaves when deleted.
class EditChapterScreen extends StatelessWidget {
  const EditChapterScreen({super.key, required this.ctx, required this.book, required this.chapter, this.handbook = false});
  final ShelfCtx ctx;
  final String book, chapter;
  final bool handbook;

  @override
  Widget build(BuildContext context) => ctx.look(handbook: handbook).scope(Loader<(Chapter, List<String>, int)>(
        load: () async => (
          await ctx.repo.loadChapter(book, chapter),
          await ctx.repo.chapterNames(book),
          (await ctx.repo.chapterNames(book)).indexOf(chapter) + 1,
        ),
        builder: (context, d, _) => _Body(ctx: ctx, book: book, chapter: chapter, loaded: d.$1, siblings: d.$2, number: d.$3, handbook: handbook),
      ));
}

class _Body extends StatefulWidget {
  const _Body({required this.ctx, required this.book, required this.chapter, required this.loaded, required this.siblings, required this.number, required this.handbook});
  final ShelfCtx ctx;
  final String book, chapter;
  final Chapter loaded;
  final List<String> siblings;
  final int number;
  final bool handbook;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late final ChapterEditSession session = ChapterEditSession(widget.ctx.repo, widget.book, widget.chapter, widget.loaded, handbook: widget.handbook);
  late final TextEditingController _name = TextEditingController(text: widget.chapter);
  late final TextEditingController _intro = TextEditingController(text: widget.loaded.intro);
  String? _error;
  bool _dirty = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _intro.dispose();
    super.dispose();
  }

  bool get _changed => _dirty || session.changed;

  void _touch() => setState(() {
        _dirty = true;
        _error = null;
      });

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    final problem = Names.validate(name, existing: widget.siblings, except: widget.chapter);
    if (problem != null) {
      setState(() => _error = problem.message);
      return;
    }
    setState(() => _busy = true);
    final services = AppScope.of(context);
    try {
      session.set(session.chapter.copyWith(intro: _intro.text.trim()));
      await session.commit();
      String? renamed;
      if (name != widget.chapter) {
        await widget.ctx.repo.renameChapter(widget.book, widget.chapter, name);
        renamed = name;
      }
      services.progressChanged();
      if (mounted) Navigator.of(context).pop(EditOutcome(saved: true, renamedTo: renamed));
    } on FormatProblem catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        await showFileError(context, e);
      }
    }
  }

  Future<void> _close() async {
    if (_changed && !await showDiscardDialog(context)) return;
    await session.cancel();
    if (mounted) Navigator.of(context).pop(EditOutcome.none);
  }

  Future<void> _delete() async {
    final n = session.before.groups.length;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete the chapter “${widget.chapter}”?',
      message: n == 0
          ? "The chapter will be deleted. This can't be undone."
          : "Its $n ${n == 1 ? 'step' : 'steps'}, their substeps and all their images will be deleted. This can't be undone.",
    );
    if (!ok || !mounted) return;
    final services = AppScope.of(context);
    try {
      await session.cancel();
      await widget.ctx.repo.deleteChapter(widget.book, widget.chapter);
      services.progressChanged();
      if (mounted) Navigator.of(context).pop(const EditOutcome(saved: true, deleted: true));
    } on FormatProblem catch (e) {
      if (mounted) await showFileError(context, e);
    }
  }

  Future<void> _edit(Step first) async {
    await Navigator.of(context).push<EditOutcome>(MaterialPageRoute(builder: (_) => NodeEditorScreen(ctx: widget.ctx, session: session, stepId: first.id)));
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final groups = session.chapter.groups;
    session.set(ChapterOps.addStep(session.chapter, afterGroup: groups.length - 1));
    final added = session.chapter.steps.last;
    await Navigator.of(context).push<EditOutcome>(MaterialPageRoute(builder: (_) => NodeEditorScreen(ctx: widget.ctx, session: session, stepId: added.id, isNew: true)));
    if (mounted) setState(() {});
  }

  String _subtitle(List<Step> g) {
    if (g.length > 1) {
      final labels = g.map((s) => s.label).toList();
      final tail = labels.length == 2 ? '${labels[0]} and ${labels[1]}' : '${labels.sublist(0, labels.length - 1).join(', ')} and ${labels.last}';
      return '${g.length} ways · $tail';
    }
    final f = StepFacts(g.first);
    final parts = [...f.parts, if (f.handbookLinks > 0) '${f.handbookLinks} handbook ${f.handbookLinks == 1 ? 'link' : 'links'}'];
    return parts.isEmpty ? 'No substeps' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final groups = session.chapter.groups;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            FormTopBar(title: 'Edit chapter', context_: '${widget.book} · Chapter ${widget.number}', onClose: _close, onDelete: _delete),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
                const FormLabel('Title', padding: EdgeInsets.fromLTRB(0, 8, 0, 8)),
                InlineNameField(label: 'Name', controller: _name, onChanged: (_) => _touch(), error: _error),
                const FormLabel('Introduction · optional'),
                GbTextField(controller: _intro, onChanged: (_) => _touch(), minLines: 2, maxLines: null),
                const FormLabel('Steps', note: 'Hold and drag to reorder'),
                if (groups.isNotEmpty)
                  DragList(
                    count: groups.length,
                    keyOf: (i) => groups[i].first.id,
                    onReorder: (from, to) => setState(() => session.set(ChapterOps.moveGroup(session.chapter, from, to))),
                    itemBuilder: (c, i) {
                      final g = groups[i];
                      final title = g.length > 1 ? '${g.first.number} · Choose one' : '${g.first.number} · ${g.first.title.isEmpty ? 'Untitled step' : g.first.title}';
                      return EditRow(index: i, title: title, subtitle: _subtitle(g), onEdit: () => _edit(g.first));
                    },
                  ),
                DashedAddButton(label: 'Add step', onPressed: _add),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: GbColors.infoCard, borderRadius: BorderRadius.circular(16)),
                  child: Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontSize: 13.5), children: [
                    const TextSpan(text: 'Saved in the book folder as '),
                    TextSpan(text: '${_name.text.trim().isEmpty ? widget.chapter : _name.text.trim()}.md', style: GbText.mono.copyWith(fontSize: 13, color: GbColors.text)),
                  ])),
                ),
              ]),
            ),
            const Divider(height: 1, color: GbColors.divider),
            Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(onPressed: _busy ? null : _save)),
          ]),
        ),
      ),
    );
  }
}
