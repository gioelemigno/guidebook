import 'package:flutter/material.dart';

import '../create/add_flows.dart';
import '../export/export_screen.dart';
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../book/book_data.dart';
import '../common/common_widgets.dart';
import '../common/delete_flows.dart';
import '../common/markdown_view.dart';
import '../common/open_link.dart';
import '../common/shelf_ctx.dart';
import '../common/shelf_look.dart';
import 'handbook_chapter_screen.dart';
import 'linked_from.dart';

class _HandbookData {
  _HandbookData(this.book, this.linked);
  final BookData book;
  final List<LinkedFrom> linked;
}

/// A handbook: landing text, chapters, and the steps that link to it (board
/// `Handbook`). Blue accent whatever the shelf type.
class HandbookScreen extends StatelessWidget {
  const HandbookScreen({super.key, required this.repo, required this.shelfName, required this.book, required this.type, this.backLabel});
  final ShelfRepository repo;
  final String shelfName;
  final String book;
  final ShelfType type;

  /// "Back to ESP32, Setup 2a.2" when the handbook was opened from a step.
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return const ShelfLook(GbAccent.handbook, Icons.menu_book_outlined).scope(Loader<_HandbookData>(
      refresh: s.progressRevision,
      load: () async => _HandbookData(await loadBookData(s, repo, book, type), await repo.linkedFrom(book)),
      builder: (context, d, reload) => _Body(ctx: ShelfCtx(repo: repo, shelfName: shelfName, type: type), data: d, book: book, backLabel: backLabel, reload: reload),
    ));
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.ctx, required this.data, required this.book, required this.backLabel, required this.reload});
  final ShelfCtx ctx;
  final _HandbookData data;
  final String book;
  final String? backLabel;
  final Future<void> Function() reload;
  String get shelfName => ctx.shelfName;

  Future<void> _push(BuildContext context, Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final b = data.book;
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
              const Spacer(),
              GbIconButton(icon: Icons.delete_outline_rounded, label: 'Delete handbook', filled: false, color: GbColors.danger, onPressed: () => _delete(context)),
              GbIconButton(icon: Icons.ios_share_rounded, label: 'Export', filled: false, onPressed: () => _push(context, ExportScreen(repo: ctx.repo, shelfName: shelfName, type: ctx.type, scope: ExportScope.book, book: book))),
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
                child: StatusChip(label: 'Handbook', background: GbColors.handbookTint, color: GbColors.handbook, icon: Icons.menu_book_outlined),
              ),
            ]),
          ),
          if (b.meta.intro.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
              child: MarkdownView(b.meta.intro, onLink: (raw) => _introLink(context, raw)),
            ),
          SectionHeader('Chapters', trailing: '${b.chapters.length}', padding: const EdgeInsets.fromLTRB(20, 24, 20, 10)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              for (var i = 0; i < b.chapters.length; i++) ...[
                Material(
                  color: GbColors.card,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _push(context, HandbookChapterScreen(ctx: ctx, book: book, chapter: b.chapters[i].name)),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 68),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(children: [
                        SizedBox(
                            width: 28,
                            child: Text('${i + 1}',
                                textAlign: TextAlign.center,
                                style: GbText.formTitle.copyWith(fontSize: 24, color: GbColors.handbook))),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.chapters[i].name, style: GbText.rowTitle.copyWith(fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(b.chapters[i].progressLine, style: GbText.rowSub),
                          ]),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              DashedAddButton(
                  label: 'Add chapter',
                  onPressed: () async {
                    await addChapter(context, ctx: ctx, book: book, handbook: true);
                    await reload();
                  }),
            ]),
          ),
          if (data.linked.isNotEmpty) ...[
          SectionHeader('Linked from', trailing: '${data.linked.length} ${data.linked.length == 1 ? 'step' : 'steps'}', padding: const EdgeInsets.fromLTRB(20, 18, 20, 10)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                for (final l in data.linked)
                  LinkedFromRow(ctx: ctx, link: l),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final gone = await deleteBookFlow(context, repo: ctx.repo, book: book, handbook: true, linkedSteps: data.linked.length);
    if (gone && context.mounted) Navigator.of(context).pop();
  }

  /// A link in the landing text: another chapter of this handbook, a book, or
  /// the web. Written relative to the handbook's `_book.md`.
  Future<void> _introLink(BuildContext context, String raw) => openLink(context, ctx,
      book: book, chapter: _firstChapter, raw: raw);

  String get _firstChapter => data.book.chapters.isEmpty ? '' : data.book.chapters.first.name;
}
