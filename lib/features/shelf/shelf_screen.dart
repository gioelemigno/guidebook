import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../book/book_screen.dart';
import '../common/common_widgets.dart';
import '../common/delete_flows.dart';
import '../common/shelf_look.dart';
import '../types/shelf_type_screen.dart';
import '../handbook/handbook_screen.dart';
import '../create/add_flows.dart';
import 'shelf_data.dart';

/// Bookshelf: its books and handbooks (boards `Shelf`, `ShelfEmpty`).
class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key, required this.ref});
  final ShelfRef ref;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository(ref);
    return Loader<ShelfData>(
      load: () => loadShelfData(repo, ref),
      builder: (context, data, reload) {
        final look = ShelfLook.of(data.type);
        return look.scope(Builder(builder: (context) => _Body(data: data, repo: repo, look: look, reload: reload)));
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data, required this.repo, required this.look, required this.reload});
  final ShelfData data;
  final ShelfRepository repo;
  final ShelfLook look;
  final Future<void> Function() reload;

  Future<void> _openBook(BuildContext context, BookEntry b) async {
    final page = b.summary.handbook
        ? HandbookScreen(repo: repo, shelfName: data.ref.name, book: b.summary.name, type: data.type)
        : BookScreen(repo: repo, shelfName: data.ref.name, book: b.summary.name, type: data.type);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    await reload();
  }

  Future<void> _delete(BuildContext context) async {
    final gone = await deleteShelfFlow(context, ref: data.ref, books: data.plainBooks.length, handbooks: data.handbooks.length);
    if (gone && context.mounted) Navigator.of(context).pop();
  }

  /// The sliders icon: the shelf type of this shelf in Shelf types (board 17d).
  Future<void> _openType(BuildContext context) async {
    final name = data.type.name;
    final known = await AppScope.of(context).types.find(name);
    if (!context.mounted) return;
    if (known == null) {
      await showNoticeDialog(context,
          title: 'Not in your Shelf types',
          message: '$name is the type this shelf was made with, but it is not in your list of Shelf types. Open Shelf types in the Library to add it again.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfTypeScreen(typeName: name)));
    await reload();
  }

  Future<void> _add(BuildContext context) async {
    await addBookOrHandbook(context, ref: data.ref, repo: repo, type: data.type);
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final a = look.accent;
    final books = data.plainBooks, handbooks = data.handbooks;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            child: Row(children: [
              GbIconButton(icon: Icons.arrow_back_ios_new_rounded, label: 'Back to the library', filled: false, onPressed: () => Navigator.of(context).maybePop()),
              const Spacer(),
              GbIconButton(icon: Icons.delete_outline_rounded, label: 'Delete bookshelf', filled: false, color: GbColors.danger, onPressed: () => _delete(context)),
              GbIconButton(icon: Icons.tune_rounded, label: 'Shelf settings and type', filled: false, onPressed: () => _openType(context)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Breadcrumb(parent: 'Library', current: data.ref.name, onParent: () => Navigator.of(context).maybePop()),
              const SizedBox(height: 8),
              Text(data.ref.name, style: GbText.pageTitle),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(label: 'Shelf type · ${data.type.name}', background: a.tint, color: a.main),
              ),
            ]),
          ),
          if (data.books.isEmpty) ...[
            const SizedBox(height: 28),
            _Empty(a: a, icon: look.icon, onAdd: () => _add(context)),
          ] else ...[
            if (books.isNotEmpty) ...[
            SectionHeader('Books', trailing: '${books.length}'),
            _Grid(children: [
              for (var i = 0; i < books.length; i++)
                _Spine(
                  title: books[i].summary.name,
                  subtitle: data.detailsLine(books[i]),
                  footer: _chapters(books[i].chapters.length),
                  spine: i.isEven ? a.main : darker(a.main, 0.12),
                  footerColor: a.main,
                  background: GbColors.card,
                  onTap: () => _openBook(context, books[i]),
                ),
            ]),
            ],
            if (handbooks.isNotEmpty) ...[
              const SectionHeader('Handbooks', trailing: null, padding: EdgeInsets.fromLTRB(20, 26, 20, 4)),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text('Shared by every book on this shelf.', style: TextStyle(fontSize: 13, color: GbColors.muted)),
              ),
              _Grid(children: [
                for (var i = 0; i < handbooks.length; i++)
                  _Spine(
                    title: handbooks[i].summary.name,
                    subtitle: handbooks[i].chapters.join(', '),
                    footer: handbooks[i].linkedCount == 0
                        ? _chapters(handbooks[i].chapters.length)
                        : '${_chapters(handbooks[i].chapters.length)} · linked ${handbooks[i].linkedCount}×',
                    spine: i.isEven ? GbColors.handbookSpine : const Color(0xFF5E9BE0),
                    footerColor: GbColors.handbook,
                    background: GbColors.handbookTint,
                    icon: Icons.menu_book_outlined,
                    onTap: () => _openBook(context, handbooks[i]),
                  ),
              ]),
            ],
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DashedAddButton(label: 'Add a book or handbook', onPressed: () => _add(context)),
            ),
          ],
        ]),
      ),
    );
  }

  static String _chapters(int n) => '$n ${n == 1 ? 'chapter' : 'chapters'}';
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final ch in children) SizedBox(width: w, height: 158, child: ch),
          ]);
        }),
      );
}

/// A book standing on the shelf: coloured spine at the left (boards `Shelf`).
class _Spine extends StatelessWidget {
  const _Spine({
    required this.title,
    required this.subtitle,
    required this.footer,
    required this.spine,
    required this.footerColor,
    required this.background,
    required this.onTap,
    this.icon,
  });
  final String title, subtitle, footer;
  final Color spine, footerColor, background;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: background,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
                topLeft: Radius.circular(6), bottomLeft: Radius.circular(6), topRight: Radius.circular(18), bottomRight: Radius.circular(18))),
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Positioned(left: 0, top: 0, bottom: 0, width: 14, child: ColoredBox(color: spine)),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 14, 12, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (icon != null) Icon(icon, size: 20, color: GbColors.handbook),
                  SizedBox(height: icon != null ? 8 : 0),
                  Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: GbText.rowTitle.copyWith(fontSize: 17, height: 1.2)),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: GbText.rowSub.copyWith(height: 1.4)),
                  ],
                ]),
                Text(footer, style: GbText.rowSub.copyWith(color: footerColor, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.a, required this.icon, required this.onAdd});
  final GbAccent a;
  final IconData icon;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: a.tint, borderRadius: BorderRadius.circular(24)),
            child: Icon(Icons.menu_book_outlined, color: a.main, size: 34),
          ),
          const SizedBox(height: 18),
          const Text('No books yet', style: GbText.formTitle),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: const Text(
                'A book holds step-by-step guides. A handbook holds reference text shared by every book on this shelf.',
                textAlign: TextAlign.center,
                style: GbText.body),
          ),
          const SizedBox(height: 22),
          DashedAddButton(label: 'Add a book or handbook', onPressed: onAdd),
        ]),
      );
}
