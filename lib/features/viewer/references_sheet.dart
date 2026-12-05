import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/gb_sheet.dart';
import '../../data/data.dart';
import '../common/shelf_ctx.dart';

/// "References": everything cited in the text of the step on screen (boards
/// `ReferencesBoard`, `ReferencesMissing`). A row opens its target.
Future<Reference?> showReferencesSheet(BuildContext context, ShelfCtx ctx, List<Reference> refs, {required String subtitle}) {
  return showGbSheet<Reference>(
    context,
    title: 'References',
    subtitle: subtitle,
    builder: (sheetContext) => FutureBuilder<List<_Row>>(
      future: _rows(ctx, refs),
      builder: (context, snap) {
        final rows = snap.data ?? const <_Row>[];
        return Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          for (final r in rows) Padding(padding: const EdgeInsets.only(bottom: 10), child: _RefCard(row: r, onTap: () => Navigator.of(sheetContext).pop(r.ref))),
        ]);
      },
    ),
  );
}

class _Row {
  _Row(this.ref, this.tag, this.title, this.subtitle);
  final Reference ref;
  final String tag, title, subtitle;
}

Future<List<_Row>> _rows(ShelfCtx ctx, List<Reference> refs) async {
  final out = <_Row>[];
  for (final r in refs) {
    final name = r.chapter ?? r.book;
    if (r.missing) {
      out.add(_Row(r, 'MISSING', r.kind == LinkKind.handbook ? r.book : name, 'Not found in this bookshelf. Fix the link in the comment.'));
      continue;
    }
    final isHandbook = await ctx.repo.isHandbook(r.book);
    switch (r.kind) {
      case LinkKind.handbook:
        out.add(_Row(r, isHandbook ? 'HANDBOOK' : 'BOOK', r.book, '${ctx.shelfName} · ${_chapters(await ctx.repo.chapterCount(r.book))}'));
      case LinkKind.chapter:
        out.add(_Row(r, isHandbook ? 'HANDBOOK CHAPTER' : 'CHAPTER', name, r.book));
      case LinkKind.step:
        out.add(_Row(r, 'STEP', r.anchor ?? name, '${r.book} · $name'));
      case LinkKind.other:
        break;
    }
  }
  return out;
}

String _chapters(int n) => '$n ${n == 1 ? 'chapter' : 'chapters'}';

class _RefCard extends StatelessWidget {
  const _RefCard({required this.row, required this.onTap});
  final _Row row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final missing = row.ref.missing;
    final color = missing ? GbColors.danger : GbColors.handbook;
    final raw = row.ref.raw;
    return Material(
      color: missing ? Colors.transparent : GbColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: missing ? BorderSide(color: GbColors.danger.withValues(alpha: 0.35)) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: missing ? const Color(0xFF3A1F1F) : GbColors.handbookStrong, borderRadius: BorderRadius.circular(12)),
              child: Icon(missing ? Icons.warning_amber_rounded : Icons.menu_book_outlined, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row.tag, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: color)),
                const SizedBox(height: 3),
                Text(row.title, style: GbText.rowTitle.copyWith(fontSize: 16)),
                const SizedBox(height: 2),
                Text(row.subtitle, style: GbText.rowSub.copyWith(fontSize: 12.5)),
                const SizedBox(height: 4),
                Text(raw, maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.mono.copyWith(fontSize: 11, color: GbColors.muted)),
              ]),
            ),
            if (!missing) const Padding(padding: EdgeInsets.only(top: 10), child: Icon(Icons.chevron_right_rounded, color: GbColors.muted)),
          ]),
        ),
      ),
    );
  }
}
