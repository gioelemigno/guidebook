import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/gb_sheet.dart';
import '../../data/data.dart';
import '../book/book_screen.dart';
import '../chapter/chapter_screen.dart';
import '../common/shelf_ctx.dart';
import '../common/shelf_look.dart';
import '../handbook/handbook_chapter_screen.dart';
import '../handbook/handbook_screen.dart';
import '../transfer/import_flow.dart';
import 'new_book_screen.dart';
import 'new_chapter_screen.dart';

/// "Add a book or handbook" on a shelf (board `NewKind`): the sheet, then the
/// form of the kind chosen, or the import. Opens what was created or imported.
Future<void> addBookOrHandbook(BuildContext context, {required ShelfRef ref, required ShelfRepository repo, required ShelfType type}) async {
  final kind = await showGbSheet<String>(
    context,
    title: 'New book or handbook',
    subtitle: 'In ${ref.name}. A book or handbook can’t be changed into the other later.',
    builder: (ctx) => ShelfLook.of(type).scope(Column(children: [
      SheetOption(icon: Icons.book_outlined, title: 'Book', description: 'A guide for one specific thing, like the ESP32 or the Arduino UNO. Has its own chapters.', onTap: () => Navigator.of(ctx).pop('book')),
      SheetOption(icon: Icons.menu_book_outlined, title: 'Handbook', description: 'General material shared by every book on this shelf, like Install Arduino IDE. Steps link to it.', tint: GbColors.handbookTint, color: GbColors.handbook, onTap: () => Navigator.of(ctx).pop('handbook')),
      SheetOption(icon: Icons.file_download_outlined, title: 'Import', description: 'Pick a book or handbook exported from Guidebook. Opens the file picker.', tint: GbColors.card2, color: GbColors.text, onTap: () => Navigator.of(ctx).pop('import')),
    ])),
  );
  if (kind == null || !context.mounted) return;
  String? name;
  var handbook = kind == 'handbook';
  if (kind == 'import') {
    name = await importBookOrHandbook(context, ref);
    if (name == null || !context.mounted) return;
    handbook = await repo.isHandbook(name);
  } else {
    final nav = Navigator.of(context);
    name = await nav.push<String>(MaterialPageRoute(
        builder: (_) => NewBookScreen(repo: repo, shelfName: ref.name, type: type, handbook: handbook)));
    if (name == null || !context.mounted) return;
  }
  if (!context.mounted) return;
  await openBookPage(context, repo: repo, shelfName: ref.name, type: type, book: name, handbook: handbook);
}

/// Opens the Book or Handbook screen.
Future<void> openBookPage(BuildContext context,
    {required ShelfRepository repo, required String shelfName, required ShelfType type, required String book, required bool handbook}) {
  final page = handbook
      ? HandbookScreen(repo: repo, shelfName: shelfName, book: book, type: type)
      : BookScreen(repo: repo, shelfName: shelfName, book: book, type: type);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

/// "Add chapter" on a book or handbook: the New chapter form, then the new
/// (empty) chapter. Returns true when a chapter was made.
Future<bool> addChapter(BuildContext context, {required ShelfCtx ctx, required String book, required bool handbook}) async {
  final number = (await ctx.repo.chapterNames(book)).length + 1;
  if (!context.mounted) return false;
  final name = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => NewChapterScreen(
          repo: ctx.repo, book: book, number: number, look: ctx.look(handbook: handbook))));
  if (name == null || !context.mounted) return false;
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => handbook ? HandbookChapterScreen(ctx: ctx, book: book, chapter: name) : ChapterScreen(ctx: ctx, book: book, chapter: name)));
  return true;
}
