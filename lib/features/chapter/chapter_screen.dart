import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/markdown_view.dart';
import '../common/open_link.dart';
import '../common/shelf_ctx.dart';
import '../edit/edit_chapter_screen.dart';
import '../edit/edit_outcome.dart';
import '../edit/media_section.dart' show DashedBox;
import '../edit/edit_session.dart';
import '../edit/node_editor_screen.dart';
import '../viewer/viewer_screen.dart';
import 'chapter_data.dart';
import 'choice_screen.dart';

/// A chapter of a book: progress, the steps in order, one button to carry on
/// (boards `Chapter`, `ChapterWatch`).
class ChapterScreen extends StatelessWidget {
  const ChapterScreen({super.key, required this.ctx, required this.book, required this.chapter});
  final ShelfCtx ctx;
  final String book;
  final String chapter;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ctx.look().scope(Loader<ChapterData>(
          refresh: s.progressRevision,
          load: () => loadChapterData(s, ctx.repo, book, chapter),
          builder: (context, data, reload) => _Body(ctx: ctx, book: book, chapter: chapter, data: data, reload: reload),
        ));
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.ctx, required this.book, required this.chapter, required this.data, required this.reload});
  final ShelfCtx ctx;
  final String book, chapter;
  final ChapterData data;
  final Future<void> Function() reload;

  ChapterFollow get f => data.follow;

  Future<void> _push(BuildContext context, Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    await reload();
  }

  /// "Edit chapter": a rename moves to the new name, a delete leaves the chapter.
  Future<void> _edit(BuildContext context) async {
    final nav = Navigator.of(context);
    final o = await nav.push<EditOutcome>(MaterialPageRoute(builder: (_) => EditChapterScreen(ctx: ctx, book: book, chapter: chapter)));
    if (o == null) return;
    if (o.deleted) {
      nav.pop();
    } else if (o.renamedTo != null) {
      await nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => ChapterScreen(ctx: ctx, book: book, chapter: o.renamedTo!)));
    } else {
      await reload();
    }
  }

  /// Something to reset: a step marked done, or a way chosen.
  bool get _canReset => data.hasStartedAnything || f.groups.any((g) => g.chosenLetter != null);

  /// "Reset progress": clears the done marks and the chosen ways of this
  /// chapter after a centred confirmation. The shelf folder is not touched.
  Future<void> _reset(BuildContext context) async {
    final services = AppScope.of(context);
    final ok = await showConfirmDialog(
      context,
      title: 'Reset progress?',
      message: 'Steps marked as done and the ways you chose in $chapter will be cleared. The guide itself is not changed.',
      confirmLabel: 'Reset',
      destructive: false,
      soft: true,
    );
    if (!ok) return;
    await ctx.repo.resetChapterProgress(book, chapter);
    services.progressChanged();
    await reload();
  }

  /// "Add step" of a chapter with no steps, or only the first one (boards
  /// `ChapterEmpty`, `ChapterOneStep`): the new step form, saved on its own.
  Future<void> _addStep(BuildContext context) async {
    final services = AppScope.of(context);
    final session = ChapterEditSession(ctx.repo, book, chapter, data.chapter);
    session.set(ChapterOps.addStep(session.chapter, afterGroup: session.chapter.groups.length - 1));
    final added = session.chapter.steps.last;
    await Navigator.of(context).push<EditOutcome>(MaterialPageRoute(
        builder: (_) => NodeEditorScreen(ctx: ctx, session: session, stepId: added.id, isNew: true, owns: true)));
    services.progressChanged();
    await reload();
  }

  Future<void> _openViewer(BuildContext context, String startLabel) =>
      _push(context, ViewerScreen(ctx: ctx, book: book, chapter: chapter, startLabel: startLabel));

  Future<void> _choose(BuildContext context, StepGroup g, {String? preselect}) =>
      _push(context, ChoiceScreen(ctx: ctx, book: book, chapter: chapter, number: g.number, preselect: preselect ?? g.chosenLetter));

  /// Opens one group: a single step or the chosen way goes to the viewer; a
  /// "choose one" step with no way chosen yet goes to the choice.
  Future<void> _openGroup(BuildContext context, StepGroup g) {
    final a = g.active;
    if (a == null) return _choose(context, g);
    return _openViewer(context, a.label);
  }

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final next = f.nextUp;
    final total = f.total;
    final started = data.hasStartedAnything || f.doneCount > 0;
    String pill;
    if (total == 0) {
      pill = '';
    } else if (next == null) {
      pill = 'Review from step 1';
    } else if (!started) {
      pill = 'Start at step ${f.groups[next].number}';
    } else {
      pill = 'Continue at step ${f.groups[next].number}';
    }
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Row(children: [
                  GbIconButton(icon: Icons.arrow_back_ios_new_rounded, label: 'Back', filled: false, onPressed: () => Navigator.of(context).maybePop()),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$book · Chapter ${data.number}', style: GbText.context.copyWith(fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: Text(chapter, style: GbText.pageTitle)),
                    GbIconButton(
                        icon: Icons.restart_alt_rounded,
                        label: 'Reset progress',
                        filled: false,
                        color: _canReset ? GbColors.text : GbColors.dashed,
                        onPressed: _canReset ? () => _reset(context) : null),
                    GbIconButton(icon: Icons.edit_outlined, label: 'Edit this chapter', filled: false, onPressed: () => _edit(context)),
                  ]),
                ]),
              ),
              if (data.chapter.intro.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: MarkdownView(data.chapter.intro, onLink: (raw) => openLink(context, ctx, book: book, chapter: chapter, raw: raw)),
                ),
              if (total == 0)
                const _NoSteps()
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(children: [
                    const Text('Progress', style: GbText.rowSub),
                    const Spacer(),
                    Text('${f.doneCount} of $total ${total == 1 ? 'step' : 'steps'}', style: GbText.rowSub.copyWith(color: GbColors.text)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(value: total == 0 ? 0 : f.doneCount / total, minHeight: 6, color: a.main, backgroundColor: GbColors.card2),
                  ),
                ),
                for (var i = 0; i < f.groups.length; i++)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: f.groups[i].hasWays
                        ? _WaysCard(group: f.groups[i], follow: f, isNext: i == next, onOpen: (g) => _openGroup(context, g), onWay: (w) => _openWay(context, f.groups[i], w), onSwitch: () => _choose(context, f.groups[i]))
                        : _StepCard(step: f.groups[i].ways.first, follow: f, isNext: i == next, onTap: () => _openGroup(context, f.groups[i]), onSub: (u) => _openViewer(context, f.groups[i].ways.first.substepLabel(u))),
                  ),
                if (total == 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: DashedAddButton(label: 'Add step', onPressed: () => _addStep(context)),
                  ),
              ],
            ]),
          ),
          if (total == 0)
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: GbColors.divider))),
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              child: SavePill(label: 'Add step', leadingIcon: Icons.add_rounded, onPressed: () => _addStep(context)),
            ),
          if (total > 0)
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: GbColors.divider))),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: SavePill(
                label: pill,
                trailingIcon: Icons.arrow_forward_rounded,
                onPressed: () => next == null ? _openViewer(context, f.groups.first.ways.first.label) : _openGroup(context, f.groups[next]),
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _openWay(BuildContext context, StepGroup g, Step way) {
    if (g.chosenLetter == way.letter) return _openViewer(context, way.label);
    return _choose(context, g, preselect: way.letter);
  }
}

/// "3 substeps · 2 photos · 1 video · code · 1 handbook link", the link count
/// in blue.
Widget _facts(Step s, {String? lead, Color? leadColor, String? tail, Color? tailColor}) {
  final facts = StepFacts(s);
  final parts = <InlineSpan>[];
  void add(String text, {Color? color}) {
    if (parts.isNotEmpty) parts.add(const TextSpan(text: ' · '));
    parts.add(TextSpan(text: text, style: color == null ? null : TextStyle(color: color)));
  }

  if (lead != null) add(lead, color: leadColor);
  for (final p in facts.parts) {
    add(p);
  }
  if (facts.handbookLinks > 0) {
    add('${facts.handbookLinks} handbook ${facts.handbookLinks == 1 ? 'link' : 'links'}', color: GbColors.handbook);
  }
  if (tail != null) add(tail, color: tailColor);
  if (parts.isEmpty) add('No substeps');
  return Text.rich(TextSpan(children: parts), style: GbText.rowSub.copyWith(fontSize: 12.5));
}

class _Circle extends StatelessWidget {
  const _Circle({required this.child, required this.color});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: child,
      );
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step, required this.follow, required this.isNext, required this.onTap, required this.onSub});
  final Step step;
  final ChapterFollow follow;
  final bool isNext;
  final VoidCallback onTap;
  final void Function(Substep) onSub;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final done = follow.isStepDone(step);
    final leading = done
        ? _Circle(color: a.done, child: Icon(Icons.check_rounded, color: a.doneText, size: 22))
        : _Circle(
            color: isNext ? a.main : GbColors.card2,
            child: Text(step.label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: isNext ? a.onMain : GbColors.muted)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Material(
        color: GbColors.card,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18), side: isNext ? BorderSide(color: a.main, width: 1.2) : BorderSide.none),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${step.label} · ${step.title}', style: GbText.rowTitle),
                  const SizedBox(height: 3),
                  _facts(step, lead: isNext ? 'Next up' : null, leadColor: a.main),
                ]),
              ),
            ]),
          ),
        ),
      ),
      if (isNext && step.substeps.isNotEmpty) _Substeps(step: step, follow: follow, onSub: onSub),
    ]);
  }
}

/// The substeps of the step that comes next, under its card.
class _Substeps extends StatelessWidget {
  const _Substeps({required this.step, required this.follow, required this.onSub});
  final Step step;
  final ChapterFollow follow;
  final void Function(Substep) onSub;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Padding(
      padding: const EdgeInsets.only(left: 26, top: 8),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 2, color: GbColors.divider),
          const SizedBox(width: 14),
          Expanded(
            child: Column(children: [
              for (final u in step.substeps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: GbColors.card,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onSub(u),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(children: [
                          follow.isSubDone(step, u)
                              ? Icon(Icons.check_circle_rounded, color: a.main, size: 22)
                              : const Icon(Icons.radio_button_unchecked_rounded, color: GbColors.dashed, size: 22),
                          const SizedBox(width: 12),
                          Expanded(child: Text('${step.substepLabel(u)} · ${u.title}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500))),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A step with ways: all the ways inside one card, "Switch way" at the top.
class _WaysCard extends StatelessWidget {
  const _WaysCard({required this.group, required this.follow, required this.isNext, required this.onOpen, required this.onWay, required this.onSwitch});
  final StepGroup group;
  final ChapterFollow follow;
  final bool isNext;
  final void Function(StepGroup) onOpen;
  final void Function(Step) onWay;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final chosen = group.active;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: GbColors.infoCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isNext && chosen == null ? a.main : GbColors.divider, width: isNext && chosen == null ? 1.2 : 1),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 6, 8),
          child: Row(children: [
            Icon(Icons.call_split_rounded, size: 18, color: GbColors.muted),
            const SizedBox(width: 8),
            Text('STEP ${group.number} · CHOOSE ONE', style: GbText.sectionLabel),
            const Spacer(),
            if (chosen != null)
              InkWell(
                onTap: onSwitch,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Text('Switch way', style: TextStyle(color: a.main, fontWeight: FontWeight.w600, fontSize: 13.5)),
                ),
              ),
          ]),
        ),
        for (final w in group.ways) ...[
          _WayRow(way: w, follow: follow, chosen: chosen == null ? null : identical(chosen, w), onTap: () => onWay(w)),
          if (chosen != null && identical(chosen, w) && isNext && w.substeps.isNotEmpty)
            _Substeps(step: w, follow: follow, onSub: (u) => onWay(w)),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}

class _WayRow extends StatelessWidget {
  const _WayRow({required this.way, required this.follow, required this.chosen, required this.onTap});
  final Step way;
  final ChapterFollow follow;

  /// null: nothing chosen yet; true: this way; false: the other way (skipped).
  final bool? chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final done = chosen == true && follow.isStepDone(way);
    final Widget leading = done
        ? _Circle(color: a.done, child: Icon(Icons.check_rounded, color: a.doneText, size: 22))
        : chosen == false
            ? const _Circle(color: GbColors.card2, child: Icon(Icons.remove_rounded, color: GbColors.muted, size: 20))
            : _Circle(
                color: chosen == true ? a.main : GbColors.card2,
                child: Text(way.label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: chosen == true ? a.onMain : GbColors.muted)));
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${way.label} · ${way.title}',
                    style: GbText.rowTitle.copyWith(color: chosen == false ? GbColors.muted : GbColors.text)),
                const SizedBox(height: 3),
                _facts(way,
                    lead: chosen == false ? 'Skipped' : null,
                    leadColor: GbColors.muted,
                    tail: chosen == true ? 'chosen' : null,
                    tailColor: a.main),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// "No steps yet" card of a new chapter (board `ChapterEmpty`).
class _NoSteps extends StatelessWidget {
  const _NoSteps();

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: CustomPaint(
        foregroundPainter: DashedBox(GbColors.dashed.withValues(alpha: 0.6)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: a.tint, shape: BoxShape.circle),
              child: Icon(Icons.menu_book_outlined, color: a.main),
            ),
            const SizedBox(height: 14),
            const Text('No steps yet', style: GbText.formTitle),
            const SizedBox(height: 8),
            const Text(
              'Each step is one action. Add a photo and a few lines of text, and break it into substeps if needed.',
              textAlign: TextAlign.center,
              style: GbText.body,
            ),
          ]),
        ),
      ),
    );
  }
}
