import 'package:flutter/material.dart' hide Step;

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_ctx.dart';
import 'edit_session.dart';
import 'node_editor_screen.dart';

/// "Step type" (boards `StepWays`, `StepWaysSingle`): a single step, or one of
/// several ways the reader picks from. Changes the [session]; the file is
/// written when the chapter is saved.
class StepWaysScreen extends StatefulWidget {
  const StepWaysScreen({super.key, required this.ctx, required this.session, required this.stepId});
  final ShelfCtx ctx;
  final ChapterEditSession session;
  final int stepId;

  @override
  State<StepWaysScreen> createState() => _State();
}

class _State extends State<StepWaysScreen> {
  ChapterEditSession get s => widget.session;

  /// The ways of the step on screen, in order.
  List<Step> get _ways {
    final n = s.step(widget.stepId)!.number;
    return s.chapter.steps.where((x) => x.number == n).toList();
  }

  Step get _step => s.step(widget.stepId)!;
  bool get _hasWays => _step.letter != null;

  void _makeWays() {
    s.set(ChapterOps.addWay(s.chapter, widget.stepId));
    setState(() {});
  }

  void _addWay() {
    s.set(ChapterOps.addWay(s.chapter, widget.stepId));
    setState(() {});
  }

  /// Back to a single step: when there are several ways the reader says which one stays.
  Future<void> _makeSingle() async {
    final ways = _ways;
    if (ways.length <= 1) {
      // One way only (e.g. just "2a"): drop the letter.
      s.set(ChapterOps.keepWay(s.chapter, ways.first.id));
      setState(() {});
      return;
    }
    final keep = await showDialog<int>(
      context: context,
      barrierColor: GbColors.backdrop.withValues(alpha: 0.85),
      builder: (_) => _KeepOne(ways: ways, current: widget.stepId),
    );
    if (keep == null) return;
    s.set(ChapterOps.keepWay(s.chapter, keep));
    setState(() {});
    if (s.step(widget.stepId) == null && mounted) Navigator.of(context).pop();
  }

  Future<void> _openWay(Step w) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => NodeEditorScreen(ctx: widget.ctx, session: s, stepId: w.id)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (s.step(widget.stepId) == null) return const SizedBox();
    final step = _step;
    final ways = _ways;
    final next = step.number + 1;
    return widget.ctx.look(handbook: s.handbook).scope(Builder(builder: (context) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            FormTopBar(title: 'Step ${step.label}'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                const Padding(padding: EdgeInsets.fromLTRB(4, 0, 0, 12), child: Text('How is this step done?', style: GbText.rowSub)),
                RadioCard<bool>(
                  value: false,
                  groupValue: _hasWays,
                  onChanged: (_) => _hasWays ? _makeSingle() : null,
                  radioAtEnd: true,
                  title: 'Single step',
                  description: 'One way to do it. Numbered ${step.number}.',
                ),
                const SizedBox(height: 10),
                RadioCard<bool>(
                  value: true,
                  groupValue: _hasWays,
                  onChanged: (_) => _hasWays ? null : _makeWays(),
                  radioAtEnd: true,
                  title: 'One of several ways',
                  description: 'The reader picks one, then continues at step $next.',
                  child: !_hasWays
                      ? null
                      : Column(children: [
                          const SizedBox(height: 12),
                          for (final w in ways)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _WayRow(way: w, isThis: w.id == widget.stepId, onTap: w.id == widget.stepId ? null : () => _openWay(w)),
                            ),
                          DashedAddButton(label: 'Add another way', onPressed: _addWay),
                        ]),
                ),
                const SizedBox(height: 12),
                if (_hasWays)
                  _note(context, const [TextSpan(text: 'Choosing '), TextSpan(text: 'Single step', style: _b), TextSpan(text: ' keeps one way and deletes the others. You will be asked which one to keep.')])
                else
                  _note(context, [
                    const TextSpan(text: 'Choosing '),
                    const TextSpan(text: 'One of several ways', style: _b),
                    TextSpan(text: ' turns this step into ${step.number}a and adds an empty ${step.number}b next to it.'),
                  ]),
              ]),
            ),
            const Divider(height: 1, color: GbColors.divider),
            Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(label: 'Done', onPressed: () => Navigator.of(context).pop())),
          ]),
        ),
      );
    }));
  }

  static const _b = TextStyle(fontWeight: FontWeight.w700, color: GbColors.text);

  Widget _note(BuildContext context, List<InlineSpan> spans) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: GbColors.infoCard, borderRadius: BorderRadius.circular(16)),
        child: Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontSize: 13.5), children: spans)),
      );
}

class _WayRow extends StatelessWidget {
  const _WayRow({required this.way, required this.isThis, required this.onTap});
  final Step way;
  final bool isThis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Material(
      color: isThis ? a.done : GbColors.background.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              SizedBox(width: 38, child: Text(way.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isThis ? a.main : GbColors.muted, fontFamily: GbFonts.heading))),
              Expanded(child: Text(way.title.isEmpty ? 'Untitled way' : way.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: GbColors.text))),
              if (isThis) Text('this step', style: TextStyle(fontSize: 12.5, color: a.main)) else const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Which way stays when the step goes back to a single step. Not drawn in the
/// design; a plain dialog in the same style as the confirm dialogs.
class _KeepOne extends StatefulWidget {
  const _KeepOne({required this.ways, required this.current});
  final List<Step> ways;
  final int current;
  @override
  State<_KeepOne> createState() => _KeepOneState();
}

class _KeepOneState extends State<_KeepOne> {
  late int _pick = widget.current;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Dialog(
      backgroundColor: GbColors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Which way do you keep?', style: GbText.formTitle),
          const SizedBox(height: 8),
          const Text("The other ways, their substeps and their images will be deleted. This can't be undone.", style: GbText.body),
          const SizedBox(height: 12),
          for (final w in widget.ways)
            InkWell(
              key: Key('keep-${w.label}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _pick = w.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Icon(_pick == w.id ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: _pick == w.id ? a.main : GbColors.dashed),
                  const SizedBox(width: 12),
                  Text(w.label, style: TextStyle(fontWeight: FontWeight.w700, color: a.main)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(w.title.isEmpty ? 'Untitled way' : w.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: GbColors.text))),
                ]),
              ),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(key: const Key('keep-confirm'), onPressed: () => Navigator.of(context).pop(_pick), child: const Text('Keep this way'))),
          ]),
        ]),
      ),
    );
  }
}
