import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../chapter/choice_screen.dart';
import '../common/common_widgets.dart';
import '../common/markdown_view.dart';
import '../common/open_link.dart';
import '../common/shelf_ctx.dart';
import '../edit/edit_outcome.dart';
import '../edit/edit_session.dart';
import '../edit/node_editor_screen.dart';
import 'media_widgets.dart';
import 'references_sheet.dart';

/// The step viewer: one substep (or step) per screen, with its photos or
/// video, its text, and the three buttons at the bottom (boards `Viewer`,
/// `ViewerVideo`). Progress is written to the phone as the reader goes.
class ViewerScreen extends StatelessWidget {
  const ViewerScreen({super.key, required this.ctx, required this.book, required this.chapter, this.startLabel, this.handbook = false});
  final ShelfCtx ctx;
  final String book, chapter;

  /// "3", "2a" or "2a.2". Null starts at the first step.
  final String? startLabel;
  final bool handbook;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ctx.look(handbook: handbook).scope(Loader<_Loaded>(
          load: () async {
            final c = await ctx.repo.loadChapter(book, chapter);
            final done = await s.progress.doneLabels(ctx.repo.shelfKey, book, chapter);
            final chosen = await s.progress.chosenWays(ctx.repo.shelfKey, book, chapter);
            return _Loaded(ChapterFollow(c, done, chosen));
          },
          builder: (context, l, _) => _Viewer(screen: this, follow: l.follow),
        ));
  }
}

class _Loaded {
  _Loaded(this.follow);
  final ChapterFollow follow;
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.screen, required this.follow});
  final ViewerScreen screen;
  final ChapterFollow follow;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final ChapterFollow _f = widget.follow;
  late int _gi;
  late Step _step;
  late List<StepPage> _pages;
  int _pi = 0;

  ShelfCtx get ctx => widget.screen.ctx;
  String get book => widget.screen.book;
  String get chapter => widget.screen.chapter;

  @override
  void initState() {
    super.initState();
    _start(widget.screen.startLabel);
  }

  /// Picks the group, step and page to open at.
  void _start(String? label) {
    var gi = 0;
    Step? step;
    if (label != null) {
      final g = _f.groupOfLabel(label);
      if (g != null) {
        gi = _f.groups.indexOf(g);
        final stepLabel = label.split('.').first;
        step = g.ways.where((w) => w.label == stepLabel).firstOrNull ?? g.active ?? g.ways.first;
      }
    }
    if (step == null) {
      final next = _f.nextUp ?? 0;
      gi = next;
      step = _f.groups[next].active ?? _f.groups[next].ways.first;
    }
    _gi = gi;
    _step = step;
    _pages = ChapterFollow.pages(step);
    _pi = 0;
    if (label != null && label.contains('.')) {
      final i = _pages.indexWhere((p) => p.label == label);
      _pi = i < 0 ? 0 : i;
    } else {
      _pi = _f.firstOpenPage(step);
    }
  }

  StepPage get _page => _pages[_pi];
  StepGroup get _group => _f.groups[_gi];
  bool get _isLastPage => _pi == _pages.length - 1;
  bool get _isLastGroup => _gi == _f.groups.length - 1;

  Future<void> _mark(String label) async {
    final s = AppScope.of(context);
    await s.progress.setDone(ctx.repo.shelfKey, book, chapter, label, true);
    _f.done.add(label);
    s.progressChanged();
  }

  /// "Done, next substep": marks this screen done and moves on.
  Future<void> _done() async {
    final p = _page;
    if (p.sub != null) {
      await _mark(p.label);
      if (_step.substeps.every((u) => _f.isSubDone(_step, u))) await _mark(_step.label);
    } else if (_step.substeps.isEmpty) {
      await _mark(_step.label);
    }
    if (!mounted) return;
    await _advance();
  }

  /// Moves on to the next screen of the step, or the next step.
  Future<void> _advance() async {
    if (!_isLastPage) {
      setState(() => _pi++);
      return;
    }
    if (_isLastGroup) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final g = _f.groups[_gi + 1];
    if (g.active == null) {
      // The next step has ways and none is chosen yet: ask first.
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (_) => ChoiceScreen(ctx: ctx, book: book, chapter: chapter, number: g.number)));
      return;
    }
    setState(() {
      _gi++;
      _step = g.active!;
      _pages = ChapterFollow.pages(_step);
      _pi = _f.firstOpenPage(_step);
    });
  }

  void _previous() {
    if (_pi > 0) setState(() => _pi--);
  }

  /// Edits the step (or the substep on screen) and saves it to the file.
  Future<void> _edit() async {
    final nav = Navigator.of(context);
    final handbook = widget.screen.handbook;
    final c = await ctx.repo.loadChapter(book, chapter);
    final fresh = c.steps.where((s) => s.label == _step.label).firstOrNull;
    if (fresh == null || !mounted) return;
    final sub = _page.sub == null ? null : fresh.substeps.elementAtOrNull(_step.substeps.indexOf(_page.sub!));
    final label = _page.sub == null ? _step.label : '${_step.label}.${_page.sub!.number}';
    final o = await nav.push<EditOutcome>(MaterialPageRoute(
      builder: (_) => NodeEditorScreen(
        ctx: ctx,
        session: ChapterEditSession(ctx.repo, book, chapter, c, handbook: handbook),
        stepId: fresh.id,
        substepId: sub?.id,
        owns: true,
      ),
    ));
    if (o == null || !o.saved) return;
    if (o.deleted) {
      nav.pop();
    } else {
      await nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => ViewerScreen(ctx: ctx, book: book, chapter: chapter, startLabel: label, handbook: handbook)));
    }
  }

  Future<void> _switchWay() async {
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => ChoiceScreen(ctx: ctx, book: book, chapter: chapter, number: _group.number, preselect: _step.letter)));
  }

  String get _backLabel => 'Back to $book, $chapter ${_page.label}';

  Future<void> _link(String raw) => openLink(context, ctx, book: book, chapter: chapter, raw: raw, backLabel: _backLabel);

  Future<void> _references(List<Reference> refs) async {
    final picked = await showReferencesSheet(context, ctx, refs, subtitle: 'Everything linked from step ${_page.label}${_page.title.isEmpty ? '' : ' · ${_page.title}'}');
    if (picked != null && mounted) await openReference(context, ctx, picked, backLabel: _backLabel);
  }

  bool _pageDone(StepPage p) => p.sub != null ? _f.isSubDone(_step, p.sub!) : _f.isStepDone(_step);

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final p = _page;
    final subCount = _step.substeps.length;
    final caption = p.sub == null
        ? 'Step ${_step.label}'
        : 'Step ${_step.label} · substep ${_step.substeps.indexOf(p.sub!) + 1} of $subCount';
    final doneLabel = _isLastPage ? (_isLastGroup ? 'Done' : 'Done, next step') : (p.sub == null && subCount > 0 ? 'Next' : 'Done, next substep');
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Row(children: [
              IconButton(tooltip: 'Back to the chapter', icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22), onPressed: () => Navigator.of(context).maybePop()),
              Expanded(
                child: Column(children: [
                  Text('$book · $chapter', maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.context),
                  Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ]),
              ),
              IconButton(tooltip: 'Edit this step', icon: const Icon(Icons.edit_outlined, size: 22), onPressed: _edit),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(children: [
              for (var i = 0; i < _pages.length; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
                    decoration: BoxDecoration(
                      color: i == _pi ? a.main : (_pageDone(_pages[i]) ? a.done : GbColors.card2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: _PageBody(
              key: ValueKey('${_step.label}/${p.label}'),
              ctx: ctx,
              book: book,
              chapter: chapter,
              page: p,
              way: _group.hasWays ? (wayIndex: _group.ways.indexOf(_step) + 1, count: _group.ways.length) : null,
              onSwitch: _switchWay,
              onLink: _link,
              onReferences: _references,
            ),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: GbColors.divider))),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(children: [
              _RoundButton(icon: Icons.chevron_left_rounded, label: 'Previous', onTap: _pi == 0 ? null : _previous),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: Material(
                    color: a.main,
                    borderRadius: BorderRadius.circular(28),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: _done,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (!(p.sub == null && subCount > 0)) ...[Icon(Icons.check_rounded, color: a.onMain, size: 22), const SizedBox(width: 10)],
                        Text(doneLabel, style: GbText.button.copyWith(fontSize: 17, color: a.onMain)),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _RoundButton(icon: Icons.chevron_right_rounded, label: 'Next without marking done', onTap: (_isLastPage && _isLastGroup) ? null : _advance),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        enabled: onTap != null,
        child: Material(
          color: GbColors.card2,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 56, height: 56, child: Icon(icon, size: 28, color: onTap == null ? GbColors.dashed : GbColors.text)),
          ),
        ),
      );
}

class _PageBody extends StatefulWidget {
  const _PageBody({super.key, required this.ctx, required this.book, required this.chapter, required this.page, required this.way, required this.onSwitch, required this.onLink, required this.onReferences});
  final ShelfCtx ctx;
  final String book, chapter;
  final StepPage page;
  final ({int wayIndex, int count})? way;
  final VoidCallback onSwitch;
  final void Function(String raw) onLink;
  final void Function(List<Reference> refs) onReferences;

  @override
  State<_PageBody> createState() => _PageBodyState();
}

class _PageBodyState extends State<_PageBody> {
  late final Future<List<Reference>> _refs = widget.ctx.repo.referencesInText(widget.book, widget.chapter, widget.page.comment);

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final p = widget.page;
    final title = p.title;
    final fields = _filledFields(p);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
      // The label and the title come first: the reader knows what the picture shows.
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Row(children: [
          Expanded(
            child: Text(_kickerLine(p), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: a.main, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          ),
          if (widget.way != null) ...[
            Text('Way ${widget.way!.wayIndex} of ${widget.way!.count} · ', style: GbText.rowSub.copyWith(fontSize: 12.5, color: GbColors.muted, fontWeight: FontWeight.w600)),
            InkWell(onTap: widget.onSwitch, child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('Switch', style: TextStyle(color: a.main, fontSize: 12.5, fontWeight: FontWeight.w700)))),
          ],
        ]),
      ),
      if (title.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
          child: Text(title, style: GbText.pageTitle.copyWith(fontSize: 26, height: 1.15)),
        ),
      if (p.media.isNotEmpty) MediaSlot(key: ValueKey(p.label), repo: widget.ctx.repo, book: widget.book, media: p.media),
      if (fields.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: p.media.isNotEmpty ? 12 : 0, bottom: 2),
          child: _FieldsBlock(fields),
        ),
      if (title.isNotEmpty || p.media.isNotEmpty || fields.isNotEmpty) const SizedBox(height: 12),
      if (p.comment.trim().isNotEmpty)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
          child: MarkdownView(p.comment, onLink: widget.onLink),
        ),
      FutureBuilder<List<Reference>>(
        future: _refs,
        builder: (context, snap) {
          final refs = snap.data ?? const <Reference>[];
          if (refs.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Material(
              color: GbColors.handbookTint,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => widget.onReferences(refs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(children: [
                    const Icon(Icons.menu_book_outlined, color: GbColors.handbook, size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('References · ${refs.length}', style: GbText.rowTitle.copyWith(fontSize: 15.5)),
                        const SizedBox(height: 2),
                        const Text('Cited in the text', style: GbText.rowSub),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    ]);
  }

  /// The filled step fields of the page as (label, text): the order of the
  /// shelf type first, fields the type does not know after them. A number shows
  /// its unit.
  List<(String, String)> _filledFields(StepPage p) {
    final defs = widget.ctx.type.stepFields;
    final names = [
      for (final d in defs) if (p.fields.containsKey(d.name)) d.name,
      for (final k in p.fields.keys) if (!defs.any((d) => d.name == k)) k,
    ];
    return [
      for (final n in names)
        if (p.fields[n]!.trim().isNotEmpty)
          (n, () {
            final d = defs.where((d) => d.name == n).firstOrNull;
            final u = d != null && d.type == FieldType.number ? d.unit : '';
            return u.isEmpty ? p.fields[n]! : '${p.fields[n]} $u';
          }())
    ];
  }

  /// "2A.2 · USE THE BOARDS MANAGER": the substep's label and the title of its
  /// step; "STEP 3" for a step shown on its own.
  String _kickerLine(StepPage p) {
    if (p.sub == null) return 'STEP ${p.label.toUpperCase()}';
    final parent = p.step.title;
    final label = p.label.toUpperCase();
    return parent.isEmpty ? label : '$label · ${parent.toUpperCase()}';
  }
}

/// The filled step fields, label at the left and value at the right (same rows
/// as the details of a book).
class _FieldsBlock extends StatelessWidget {
  const _FieldsBlock(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(color: GbColors.infoCard, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            constraints: const BoxConstraints(minHeight: 44),
            decoration: BoxDecoration(border: i == rows.length - 1 ? null : const Border(bottom: BorderSide(color: GbColors.divider))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Text(rows[i].$1, style: GbText.rowSub.copyWith(fontSize: 14)),
              const SizedBox(width: 16),
              Expanded(child: Text(rows[i].$2, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, color: GbColors.text))),
            ]),
          ),
      ]),
    );
  }
}
