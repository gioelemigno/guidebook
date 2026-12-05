import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_ctx.dart';
import 'comment_editor.dart';
import 'edit_outcome.dart';
import 'edit_session.dart';
import 'form_widgets.dart';
import 'media_section.dart';
import 'step_fields_screen.dart';
import 'step_ways_screen.dart';

/// Editor of one step or one substep (boards `Editor`, `EditorSingle`,
/// `SubstepEditor`, `NewSubstep`). Both have a title, media and a comment; a
/// step also lists its substeps and a way-count chip, a substep is the last level.
///
/// With [owns] the screen saves the chapter file itself (opened from the step
/// viewer). Without it, Save only hands the changes to the [session] of the
/// "Edit chapter" screen, which writes the file.
class NodeEditorScreen extends StatefulWidget {
  const NodeEditorScreen({
    super.key,
    required this.ctx,
    required this.session,
    required this.stepId,
    this.substepId,
    this.isNew = false,
    this.owns = false,
  });
  final ShelfCtx ctx;
  final ChapterEditSession session;
  final int stepId;

  /// Null edits the step itself.
  final int? substepId;

  /// Just added: closing without Save removes it again.
  final bool isNew;
  final bool owns;

  @override
  State<NodeEditorScreen> createState() => _NodeEditorState();
}

class _NodeEditorState extends State<NodeEditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _comment;
  late List<MediaRef> _media;
  late Map<String, String> _fields;
  bool _dirty = false;
  bool _busy = false;

  ChapterEditSession get session => widget.session;
  bool get _isSubstep => widget.substepId != null;
  Step get _step => session.step(widget.stepId)!;
  Substep get _sub => _step.substeps.firstWhere((u) => u.id == widget.substepId);

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _isSubstep ? _sub.title : _step.title);
    _comment = TextEditingController(text: _isSubstep ? _sub.comment : _step.comment);
    _media = [..._isSubstep ? _sub.media : _step.media];
    _fields = {..._isSubstep ? _sub.fields : _step.fields};
    // A node that was just added counts as changed: it must be saved or removed.
    _dirty = widget.isNew;
  }

  @override
  void dispose() {
    _title.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _touch() => setState(() => _dirty = true);

  /// Writes the typed text and the media into the session.
  void _sync() {
    if (session.step(widget.stepId) == null) return;
    final title = _title.text.trim();
    final comment = _comment.text.trimRight();
    if (_isSubstep) {
      session.updateSubstep(widget.stepId, _sub.copyWith(title: title, media: _media, fields: _fields, comment: comment));
    } else {
      session.updateStep(_step.copyWith(title: title, media: _media, fields: _fields, comment: comment));
    }
  }

  Future<void> _finish(EditOutcome o) async {
    if (widget.owns) {
      if (o.saved || o.deleted) {
        await session.commit();
        if (mounted) AppScope.of(context).progressChanged();
      } else {
        await session.cancel();
      }
    }
    if (mounted) Navigator.of(context).pop(widget.owns && (o.saved || o.deleted) ? EditOutcome(saved: true, deleted: o.deleted) : o);
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _sync();
      await _finish(const EditOutcome(saved: true));
    } on FormatProblem catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        await showFileError(context, e);
      }
    }
  }

  Future<void> _close() async {
    final ask = widget.isNew ? _hasContent : _dirty;
    if (ask && !await showDiscardDialog(context)) return;
    if (!mounted) return;
    if (widget.isNew) _removeSelf();
    await _finish(EditOutcome.none);
  }

  bool get _hasContent => _title.text.trim().isNotEmpty || _comment.text.trim().isNotEmpty || _media.isNotEmpty || _fields.isNotEmpty;

  void _removeSelf() {
    if (session.step(widget.stepId) == null) return;
    session.set(_isSubstep ? ChapterOps.removeSubstep(session.chapter, widget.substepId!) : ChapterOps.removeStep(session.chapter, widget.stepId));
  }

  Future<void> _delete() async {
    final ways = _wayCount;
    final ok = await showConfirmDialog(
      context,
      title: _isSubstep ? 'Delete this substep?' : (ways > 1 ? 'Delete this way?' : 'Delete this step?'),
      message: _isSubstep
          ? "The substep and its images will be deleted. This can't be undone."
          : (ways > 1 ? "The way, its substeps and its images will be deleted. This can't be undone." : "The step, its substeps and its images will be deleted. This can't be undone."),
    );
    if (!ok || !mounted) return;
    _removeSelf();
    await _finish(const EditOutcome(saved: true, deleted: true));
  }

  int get _wayCount {
    final n = _step.number;
    return session.chapter.steps.where((s) => s.number == n).length;
  }

  Future<void> _openWays() async {
    _sync();
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => StepWaysScreen(ctx: widget.ctx, session: session, stepId: widget.stepId)));
    if (!mounted) return;
    if (session.step(widget.stepId) == null) {
      // The way this editor was on was removed when the step became single.
      await _finish(const EditOutcome(saved: true, deleted: true));
    } else {
      setState(() {});
    }
  }

  Future<void> _openSubstep(Substep u, {bool isNew = false}) async {
    _sync();
    await Navigator.of(context).push<EditOutcome>(MaterialPageRoute(
      builder: (_) => NodeEditorScreen(ctx: widget.ctx, session: session, stepId: widget.stepId, substepId: u.id, isNew: isNew),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _addSubstep() async {
    _sync();
    session.set(ChapterOps.addSubstep(session.chapter, widget.stepId));
    await _openSubstep(_step.substeps.last, isNew: true);
  }

  /// The step fields the shelf type offers in this chapter.
  List<StepFieldDef> get _defs => widget.ctx.type.stepFieldsFor(session.name);

  Future<void> _openFields() async {
    final step = _step;
    final got = await Navigator.of(context).push<Map<String, String>>(MaterialPageRoute(
      builder: (_) => StepFieldsScreen(
        ctx: widget.ctx,
        defs: _defs,
        values: _fields,
        contextText: '${session.name} · ${_isSubstep ? 'Substep ${step.substepLabel(_sub)}' : 'Step ${step.label}'}',
        handbook: session.handbook,
      ),
    ));
    if (got == null || !mounted) return;
    setState(() {
      _fields = got;
      _dirty = true;
    });
  }

  String get _where => _isSubstep ? 'substep ${_step.substepLabel(_sub)}' : 'step ${_step.label}';

  @override
  Widget build(BuildContext context) {
    final step = session.step(widget.stepId);
    if (step == null) return const SizedBox();
    final ways = _wayCount;
    final lettered = step.letter != null;
    final chapterName = session.name;
    final String titleText;
    final String contextText;
    if (_isSubstep) {
      titleText = widget.isNew ? 'New substep' : 'Edit substep ${step.substepLabel(_sub)}';
      contextText = 'Step ${step.label}${step.title.isEmpty ? '' : ' · ${step.title}'}';
    } else {
      titleText = widget.isNew ? 'New step' : 'Edit step ${step.label}';
      final wayIndex = session.chapter.steps.where((s) => s.number == step.number).toList().indexWhere((s) => s.id == step.id) + 1;
      contextText = '${session.book} · $chapterName${lettered ? ' · way $wayIndex of $ways' : ''}';
    }
    return widget.ctx.look(handbook: session.handbook).scope(Builder(builder: (context) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              FormTopBar(
                title: titleText,
                context_: contextText,
                onClose: _close,
                onDelete: widget.isNew ? null : _delete,
                trailing: _isSubstep ? null : _WayChip(count: ways, onTap: _openWays),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
                  const FormLabel('Title', padding: EdgeInsets.fromLTRB(0, 8, 0, 8)),
                  GbTextField(
                    controller: _title,
                    onChanged: (_) => _touch(),
                    hint: _isSubstep ? 'For example Paste the Boards Manager URL' : 'For example Select the board and port',
                  ),
                  MediaSection(
                    session: session,
                    media: _media,
                    onChanged: (m) => setState(() {
                      _media = m;
                      _dirty = true;
                    }),
                  ),
                  if (_defs.isNotEmpty) ...[
                    FormLabel('Fields', note: '${_defs.length} in this chapter'),
                    FieldsRow(defs: _defs, values: _fields, onTap: _openFields),
                  ],
                  const FormLabel('Comment · Markdown'),
                  CommentEditor(ctx: widget.ctx, book: session.book, where: _where, controller: _comment, onChanged: _touch),
                  const SizedBox(height: 14),
                  ReferencesSummary(ctx: widget.ctx, book: session.book, chapter: session.name, text: _comment.text),
                  if (!_isSubstep) ..._substeps(step),
                  if (_isSubstep && widget.isNew) ...[
                    const SizedBox(height: 14),
                    const InfoNote(text: "A substep is the last level. It can't contain further substeps."),
                  ],
                ]),
              ),
              const Divider(height: 1, color: GbColors.divider),
              Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(onPressed: _busy ? null : _save)),
            ]),
          ),
        ),
      );
    }));
  }

  List<Widget> _substeps(Step step) => [
        const FormLabel('Substeps', note: 'Hold and drag to reorder', padding: EdgeInsets.fromLTRB(0, 22, 0, 8)),
        if (step.substeps.isNotEmpty)
          DragList(
            count: step.substeps.length,
            keyOf: (i) => step.substeps[i].id,
            onReorder: (from, to) {
              _sync();
              setState(() => session.set(ChapterOps.moveSubstep(session.chapter, widget.stepId, from, to)));
            },
            itemBuilder: (c, i) {
              final u = step.substeps[i];
              return EditRow(index: i, title: step.substepHeading(u).replaceFirst(' ', ' · '), onEdit: () => _openSubstep(u));
            },
          ),
        DashedAddButton(label: 'Add substep', onPressed: _addSubstep),
      ];
}

/// The round chip with the number of ways at the top right (opens "Step type").
class _WayChip extends StatelessWidget {
  const _WayChip({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Semantics(
      button: true,
      label: 'Step type',
      child: InkWell(
        key: const Key('way-chip'),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(24)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.call_split_rounded, size: 20, color: a.main),
            const SizedBox(width: 6),
            Text('$count', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: GbColors.text)),
          ]),
        ),
      ),
    );
  }
}
