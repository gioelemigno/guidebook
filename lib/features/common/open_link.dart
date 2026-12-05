import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../book/book_screen.dart';
import '../chapter/chapter_screen.dart';
import '../handbook/handbook_chapter_screen.dart';
import '../handbook/handbook_screen.dart';
import '../viewer/viewer_screen.dart';
import 'shelf_ctx.dart';

void _say(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: GbColors.card2, behavior: SnackBarBehavior.floating));
}

final _webLink = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:');

/// A tap on a link written in the text of [chapter] of [book]. Web links open
/// in the browser; links inside the shelf open the handbook, chapter or step.
/// [backLabel] is the text of the back button on a handbook reached from a
/// step ("Back to ESP32, Setup 2a.2").
Future<void> openLink(BuildContext context, ShelfCtx ctx,
    {required String book, required String chapter, required String raw, String? backLabel}) async {
  if (_webLink.hasMatch(raw)) {
    final uri = Uri.tryParse(raw);
    final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) _say(context, 'This link cannot be opened.');
    return;
  }
  final Reference? ref;
  try {
    ref = await ctx.repo.resolveLink(book, chapter, raw);
  } on FormatProblem {
    if (context.mounted) _say(context, 'That chapter cannot be read.');
    return;
  }
  if (!context.mounted) return;
  if (ref == null) {
    _say(context, 'This link does not lead to a book or chapter.');
    return;
  }
  await openReference(context, ctx, ref, backLabel: backLabel);
}

/// Opens what a reference points to (a row of the References sheet, or a link).
Future<void> openReference(BuildContext context, ShelfCtx ctx, Reference ref, {String? backLabel}) async {
  if (ref.missing) {
    _say(context, 'That link cannot be found in this bookshelf.');
    return;
  }
  final isHandbook = await ctx.repo.isHandbook(ref.book);
  if (!context.mounted) return;
  final nav = Navigator.of(context);
  Future<void> go(Widget page) => nav.push(MaterialPageRoute<void>(builder: (_) => page));
  switch (ref.kind) {
    case LinkKind.handbook:
      await go(isHandbook
          ? HandbookScreen(repo: ctx.repo, shelfName: ctx.shelfName, book: ref.book, type: ctx.type, backLabel: backLabel)
          : BookScreen(repo: ctx.repo, shelfName: ctx.shelfName, book: ref.book, type: ctx.type));
    case LinkKind.chapter:
      await go(isHandbook
          ? HandbookChapterScreen(ctx: ctx, book: ref.book, chapter: ref.chapter!, backLabel: backLabel)
          : ChapterScreen(ctx: ctx, book: ref.book, chapter: ref.chapter!));
    case LinkKind.step:
      final label = RegExp(r'^\d+[a-z]?(\.\d+)?').firstMatch(ref.anchor ?? '')?.group(0);
      await go(ViewerScreen(ctx: ctx, book: ref.book, chapter: ref.chapter!, startLabel: label, handbook: isHandbook));
    case LinkKind.other:
      break;
  }
}
