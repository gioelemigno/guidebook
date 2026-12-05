import 'package:flutter/material.dart' hide Step;

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/markdown_view.dart';
import '../common/open_link.dart';
import '../common/shelf_ctx.dart';
import '../viewer/media_widgets.dart';
import '../viewer/viewer_screen.dart';
import '../edit/edit_chapter_screen.dart';
import '../edit/edit_outcome.dart';
import 'linked_from.dart';

class _Data {
  _Data(this.chapter, this.number, this.linked, this.done);
  final Chapter chapter;
  final int number;
  final List<LinkedFrom> linked;
  final Set<String> done;
}

/// A chapter of a handbook: the text it opens with, its steps as a list, and
/// who links to it (board `HandbookChapter`). A step opens in the viewer.
class HandbookChapterScreen extends StatelessWidget {
  const HandbookChapterScreen({super.key, required this.ctx, required this.book, required this.chapter, this.backLabel});
  final ShelfCtx ctx;
  final String book, chapter;
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ctx.look(handbook: true).scope(Loader<_Data>(
          refresh: s.progressRevision,
          load: () async {
            final c = await ctx.repo.loadChapter(book, chapter);
            final names = await ctx.repo.chapterNames(book);
            final done = await s.progress.doneLabels(ctx.repo.shelfKey, book, chapter);
            return _Data(c, names.indexOf(chapter) + 1, await ctx.repo.linkedFromChapter(book, chapter), done);
          },
          builder: (context, d, reload) => _Body(ctx: ctx, book: book, chapter: chapter, data: d, backLabel: backLabel, reload: reload),
        ));
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.ctx, required this.book, required this.chapter, required this.data, required this.backLabel, required this.reload});
  final ShelfCtx ctx;
  final String book, chapter;
  final _Data data;
  final String? backLabel;
  final Future<void> Function() reload;

  Future<void> _openStep(BuildContext context, Step s) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ViewerScreen(ctx: ctx, book: book, chapter: chapter, startLabel: s.label, handbook: true)));
    await reload();
  }

  /// "Edit chapter": a rename moves to the new name, a delete leaves the chapter.
  Future<void> _edit(BuildContext context) async {
    final nav = Navigator.of(context);
    final o = await nav.push<EditOutcome>(MaterialPageRoute(builder: (_) => EditChapterScreen(ctx: ctx, book: book, chapter: chapter, handbook: true)));
    if (o == null) return;
    if (o.deleted) {
      nav.pop();
    } else if (o.renamedTo != null) {
      await nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => HandbookChapterScreen(ctx: ctx, book: book, chapter: o.renamedTo!, backLabel: backLabel)));
    } else {
      await reload();
    }
  }

  /// First line of the step's text without Markdown marks, for the row.
  String _summary(Step s) {
    final text = s.comment.trim().isEmpty && s.substeps.isNotEmpty ? s.substeps.first.comment : s.comment;
    final blocks = text.split(RegExp(r'\n\s*\n'));
    for (final b in blocks) {
      final t = b.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '').replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1)!).replaceAll(RegExp(r'[*_`#]'), '').replaceAll('\n', ' ').trim();
      if (t.isNotEmpty && !t.startsWith('-')) return t;
    }
    return '';
  }

  MediaRef? _thumb(Step s) {
    for (final m in [...s.media, for (final u in s.substeps) ...u.media]) {
      if (!m.isVideo) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = data.chapter;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            child: Row(children: [
              if (backLabel == null)
                GbIconButton(icon: Icons.arrow_back_ios_new_rounded, label: 'Back', filled: false, onPressed: () => Navigator.of(context).maybePop())
              else
                BackLabelButton(label: backLabel!),
              if (backLabel == null) const Spacer(),
              GbIconButton(icon: Icons.edit_outlined, label: 'Edit this chapter', filled: false, onPressed: () => _edit(context)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Breadcrumb(parent: book, current: 'Chapter ${data.number}', color: GbColors.handbook),
              const SizedBox(height: 8),
              Text(chapter, style: GbText.pageTitle),
              const SizedBox(height: 10),
              const Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(label: 'Handbook chapter', background: GbColors.handbookTint, color: GbColors.handbook, icon: Icons.menu_book_outlined),
              ),
            ]),
          ),
          if (c.intro.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: MarkdownView(c.intro, onLink: (raw) => openLink(context, ctx, book: book, chapter: chapter, raw: raw)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Text('STEPS', style: GbText.sectionLabel),
          ),
          if (c.groups.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('This chapter has no steps yet.', style: GbText.rowSub))
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                for (final s in c.steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: GbColors.card,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _openStep(context, s),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 64,
                                height: 64,
                                child: _thumb(s) == null
                                    ? const ColoredBox(color: GbColors.card2, child: Icon(Icons.article_outlined, color: GbColors.muted))
                                    : MediaImage(ctx.repo, book, _thumb(s)!, width: 200),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Expanded(child: Text('${s.label} · ${s.title}', style: GbText.rowTitle.copyWith(fontSize: 15.5))),
                                  if (data.done.contains(s.label)) Icon(Icons.check_circle_rounded, size: 18, color: context.accent.main),
                                ]),
                                if (_summary(s).isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(_summary(s), maxLines: 2, overflow: TextOverflow.ellipsis, style: GbText.body.copyWith(fontSize: 13)),
                                ],
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          SectionHeader('Linked from', trailing: '${data.linked.length} ${data.linked.length == 1 ? 'step' : 'steps'}', padding: const EdgeInsets.fromLTRB(20, 14, 20, 10)),
          if (data.linked.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('No step links to this chapter yet.', style: GbText.rowSub))
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [for (final l in data.linked) LinkedFromRow(ctx: ctx, link: l)]),
            ),
        ]),
      ),
    );
  }
}
