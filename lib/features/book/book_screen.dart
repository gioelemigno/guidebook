import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/gb_sheet.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../chapter/chapter_screen.dart';
import '../common/common_widgets.dart';
import '../common/delete_flows.dart';
import '../common/shelf_ctx.dart';
import '../common/shelf_look.dart';
import '../create/add_flows.dart';
import '../edit/media_section.dart' show DashedBox;
import '../export/export_screen.dart';
import 'book_data.dart';
import 'book_details_edit_screen.dart';

/// A book: details and chapters (boards `Book`, `BookOther`, `BookChapters`).
class BookScreen extends StatelessWidget {
  const BookScreen({super.key, required this.repo, required this.shelfName, required this.book, required this.type});
  final ShelfRepository repo;
  final String shelfName;
  final String book;
  final ShelfType type;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final look = ShelfLook.of(type);
    return look.scope(Loader<BookData>(
      refresh: s.progressRevision,
      load: () => loadBookData(s, repo, book, type),
      builder: (context, data, reload) => _Body(
          data: data, repo: repo, shelfName: shelfName, book: book, type: type, reload: reload),
    ));
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data, required this.repo, required this.shelfName, required this.book, required this.type, required this.reload});
  final BookData data;
  final ShelfRepository repo;
  final String shelfName, book;
  final ShelfType type;
  final Future<void> Function() reload;

  Future<void> _editDetails(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => BookDetailsEditScreen(repo: repo, book: book, type: type, meta: data.meta)));
    if (saved == true) await reload();
  }

  Future<void> _openChapter(BuildContext context, String chapter) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ChapterScreen(ctx: ShelfCtx(repo: repo, shelfName: shelfName, type: type), book: book, chapter: chapter)));
    await reload();
  }

  Future<void> _export(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ExportScreen(repo: repo, shelfName: shelfName, type: type, scope: ExportScope.book, book: book)));

  Future<void> _delete(BuildContext context) async {
    if (await deleteBookFlow(context, repo: repo, book: book, handbook: false) && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _addChapter(BuildContext context) async {
    await addChapter(context, ctx: ShelfCtx(repo: repo, shelfName: shelfName, type: type), book: book, handbook: false);
    await reload();
  }

  Future<void> _addStandard(BuildContext context) async {
    final have = data.chapters.map((c) => c.name).join(', ');
    final picked = await showGbSheet<StandardChapter>(
      context,
      title: 'Add a standard chapter',
      subtitle: 'From the shelf type · ${type.name}. Tap one to add it to $book.${have.isEmpty ? '' : ' $have ${data.chapters.length == 1 ? 'is' : 'are'} already in this book.'}',
      builder: (ctx) => Column(children: [
        for (final c in data.missingStandard)
          _StandardRow(chapter: c, onTap: () => Navigator.of(ctx).pop(c)),
      ]),
    );
    if (picked == null) return;
    try {
      await repo.createChapter(book, picked.name, chapter: Chapter(intro: picked.description));
      await reload();
    } on NameException catch (e) {
      if (context.mounted) await showNoticeDialog(context, title: "This chapter can't be added", message: e.problem.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fieldNames = type.fields.map((f) => f.name).toSet();
    final other = {for (final e in data.meta.details.entries) if (!fieldNames.contains(e.key)) e.key: e.value};
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
         Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            child: Row(children: [
              GbIconButton(icon: Icons.arrow_back_ios_new_rounded, label: 'Back', filled: false, onPressed: () => Navigator.of(context).maybePop()),
              const Spacer(),
              GbIconButton(icon: Icons.delete_outline_rounded, label: 'Delete book', filled: false, color: GbColors.danger, onPressed: () => _delete(context)),
              GbIconButton(icon: Icons.ios_share_rounded, label: 'Export', filled: false, onPressed: () => _export(context)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Breadcrumb(parent: shelfName, current: book, onParent: () => Navigator.of(context).maybePop()),
              const SizedBox(height: 8),
              Text(book, style: GbText.pageTitle),
              const SizedBox(height: 10),
              const Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(label: 'Book', background: GbColors.card, color: GbColors.text),
              ),
            ]),
          ),
          if (type.fields.isNotEmpty) ...[
            _DetailsHeader(onEdit: () => _editDetails(context)),
            _Card(children: [
              for (final f in type.fields)
                _KV(f.name, data.meta.details[f.name] ?? '', last: f == type.fields.last),
            ]),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('Fields come from the shelf type.', style: GbText.rowSub),
            ),
          ],
          if (other.isNotEmpty) ...[
            const SectionHeader('Other details', icon: Icons.lock_outline_rounded, padding: EdgeInsets.fromLTRB(20, 24, 20, 10)),
            _Card(children: [
              for (final e in other.entries) _KV(e.key, e.value, last: e.key == other.keys.last),
            ]),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                  "These come from another shelf type. They stay in the file, and you can't edit them here.",
                  style: GbText.rowSub),
            ),
          ],
          SectionHeader('Chapters',
              trailing: data.chapters.isEmpty ? null : '${data.chapters.length}',
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10)),
          if (data.chapters.isEmpty)
            const _NoChapters()
          else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              for (var i = 0; i < data.chapters.length; i++) ...[
                _ChapterRowTile(
                    index: i + 1,
                    row: data.chapters[i],
                    onTap: () => _openChapter(context, data.chapters[i].name)),
                const SizedBox(height: 10),
              ],
              if (data.missingStandard.isNotEmpty) ...[
                DashedAddButton(
                    label: 'Add a standard chapter · ${data.missingStandard.length} left',
                    onPressed: () => _addStandard(context)),
                const SizedBox(height: 10),
              ],
              DashedAddButton(label: 'Add chapter', onPressed: () => _addChapter(context)),
            ]),
          ),
          ]),
         ),
         if (data.chapters.isEmpty)
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: GbColors.divider))),
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            child: Column(children: [
              SavePill(label: 'Add chapter', onPressed: () => _addChapter(context)),
              if (data.missingStandard.isNotEmpty)
                QuietLink(accent: true, label: 'Add a standard chapter from the shelf type', onPressed: () => _addStandard(context))
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Board `BookEmpty`: the dashed card shown while a book has no chapter.
class _NoChapters extends StatelessWidget {
  const _NoChapters();

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
            const Text('No chapters yet', style: GbText.formTitle),
            const SizedBox(height: 8),
            const Text(
              'A book is made of chapters, and a chapter of steps. Add the first chapter to begin.',
              textAlign: TextAlign.center,
              style: GbText.body,
            ),
          ]),
        ),
      ),
    );
  }
}

class _DetailsHeader extends StatelessWidget {
  const _DetailsHeader({required this.onEdit});
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
        child: Row(children: [
          Text('Details', style: GbText.formTitle.copyWith(fontSize: 18)),
          const Spacer(),
          GbIconButton(icon: Icons.edit_outlined, label: 'Edit details', filled: false, onPressed: onEdit, color: GbColors.muted),
        ]),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
        child: Column(children: children),
      );
}

class _KV extends StatelessWidget {
  const _KV(this.k, this.v, {this.last = false});
  final String k, v;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: GbColors.divider))),
        child: Row(children: [
          Text(k, style: const TextStyle(fontSize: 14, color: GbColors.muted)),
          const SizedBox(width: 16),
          Expanded(
              child: Text(v.isEmpty ? '—' : v,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, color: v.isEmpty ? GbColors.muted : GbColors.text))),
        ]),
      );
}

class _ChapterRowTile extends StatelessWidget {
  const _ChapterRowTile({required this.index, required this.row, required this.onTap});
  final int index;
  final ChapterRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              SizedBox(
                  width: 28,
                  child: Text('$index',
                      textAlign: TextAlign.center,
                      style: GbText.formTitle.copyWith(fontSize: 24, color: context.accent.main))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(row.name, style: GbText.rowTitle.copyWith(fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(row.progressLine, style: GbText.rowSub),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
            ]),
          ),
        ),
      );
}

class _StandardRow extends StatelessWidget {
  const _StandardRow({required this.chapter, required this.onTap});
  final StandardChapter chapter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: GbColors.card,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(chapter.name, style: GbText.rowTitle),
                    if (chapter.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(chapter.description, style: GbText.rowSub.copyWith(fontSize: 13)),
                    ],
                  ]),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: context.accent.tint, shape: BoxShape.circle),
                  child: Icon(Icons.add_rounded, color: context.accent.main),
                ),
              ]),
            ),
          ),
        ),
      );
}
