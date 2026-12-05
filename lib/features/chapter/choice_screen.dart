import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_ctx.dart';
import '../viewer/viewer_screen.dart';
import 'chapter_data.dart';

const _words = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine'];

/// "Step 2 · Choose one": the reader picks the way, then the viewer starts
/// (boards `ChoiceBoard`, `ChoiceWatch`). X goes back to the chapter.
class ChoiceScreen extends StatelessWidget {
  const ChoiceScreen({super.key, required this.ctx, required this.book, required this.chapter, required this.number, this.preselect});
  final ShelfCtx ctx;
  final String book, chapter;
  final int number;
  final String? preselect;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ctx.look().scope(Loader<ChapterData>(
          load: () => loadChapterData(s, ctx.repo, book, chapter),
          builder: (context, data, reload) => _Body(ctx: ctx, book: book, chapter: chapter, data: data, number: number, preselect: preselect),
        ));
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.ctx, required this.book, required this.chapter, required this.data, required this.number, this.preselect});
  final ShelfCtx ctx;
  final String book, chapter;
  final ChapterData data;
  final int number;
  final String? preselect;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  String? _letter;

  StepGroup? get _group => widget.data.follow.groups.where((g) => g.number == widget.number).firstOrNull;

  @override
  void initState() {
    super.initState();
    final g = _group;
    _letter = widget.preselect ?? g?.ways.first.letter;
  }

  Future<void> _start() async {
    final g = _group!;
    final s = AppScope.of(context);
    await s.progress.setChosenWay(widget.ctx.repo.shelfKey, widget.book, widget.chapter, g.number, _letter!);
    s.progressChanged();
    if (!mounted) return;
    final way = g.ways.firstWhere((w) => w.letter == _letter);
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => ViewerScreen(ctx: widget.ctx, book: widget.book, chapter: widget.chapter, startLabel: way.label)));
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;
    if (g == null) {
      return Scaffold(
        appBar: AppBar(leading: const CloseButton()),
        body: const Center(child: Text('This step cannot be found any more.', style: GbText.body)),
      );
    }
    final groups = widget.data.follow.groups;
    final after = groups.indexOf(g) + 1 < groups.length ? groups[groups.indexOf(g) + 1].number : null;
    final count = g.ways.length;
    final intro = '${count < _words.length ? _words[count] : '$count'} ways to reach the same result. '
        '${after == null ? 'Then the chapter is done.' : 'Then you continue at step $after.'}';
    final a = context.accent;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
            child: Row(children: [
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded, size: 26), onPressed: () => Navigator.of(context).maybePop()),
              const SizedBox(width: 4),
              Text('Step ${g.number} · Choose one', style: GbText.formTitle),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
              Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text(intro, style: GbText.body.copyWith(fontSize: 13.5))),
              for (final w in g.ways)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WayCard(way: w, selected: w.letter == _letter, onTap: () => setState(() => _letter = w.letter), accent: a),
                ),
              const InfoNote(text: 'You can switch way later from the step.'),
            ]),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: GbColors.divider))),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: SavePill(label: 'Start ${g.number}${_letter ?? ''}', onPressed: _letter == null ? null : _start),
          ),
        ]),
      ),
    );
  }
}

class _WayCard extends StatelessWidget {
  const _WayCard({required this.way, required this.selected, required this.onTap, required this.accent});
  final Step way;
  final bool selected;
  final VoidCallback onTap;
  final GbAccent accent;

  /// First paragraph of the comment as plain text, for the description.
  String get _description {
    if (way.comment.trim().isEmpty) return '';
    return way.comment
        .split(RegExp(r'\n\s*\n'))
        .first
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
        .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1)!)
        .replaceAll(RegExp(r'[*_`]'), '')
        .replaceAll('\n', ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final facts = StepFacts(way);
    final sub = facts.parts.where((p) => !p.contains('code')).join(' · ');
    final description = _description;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? accent.tint : GbColors.card,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), side: BorderSide(color: selected ? accent.main : Colors.transparent, width: 1.2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: selected ? accent.done : GbColors.card2, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: Text(way.label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: selected ? accent.doneText : GbColors.muted)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(way.title, style: GbText.rowTitle.copyWith(fontSize: 16)),
                  if (sub.isNotEmpty) ...[const SizedBox(height: 3), Text(sub, style: GbText.rowSub.copyWith(fontSize: 12.5))],
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(description, style: GbText.body.copyWith(fontSize: 14, color: GbColors.text.withValues(alpha: 0.85)), maxLines: 4, overflow: TextOverflow.ellipsis),
                  ],
                ]),
              ),
              const SizedBox(width: 10),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? null : Colors.white, border: selected ? Border.all(color: accent.main, width: 2) : null),
                child: selected ? Center(child: Container(width: 12, height: 12, decoration: BoxDecoration(color: accent.main, shape: BoxShape.circle))) : null,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
