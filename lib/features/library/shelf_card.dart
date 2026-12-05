import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import 'shelf_spines.dart';

/// One bookshelf on the Library (boards `Main`, `MainMissing`).
class ShelfCard extends StatelessWidget {
  const ShelfCard({super.key, required this.summary, required this.onOpen, required this.onChooseAgain});
  final ShelfSummary summary;
  final VoidCallback onOpen;
  final VoidCallback onChooseAgain;

  @override
  Widget build(BuildContext context) {
    switch (summary.status) {
      case ShelfStatus.missing:
        return _Missing(summary: summary, onChooseAgain: onChooseAgain);
      case ShelfStatus.broken:
        return _Broken(summary: summary, onOpen: onOpen);
      case ShelfStatus.ok:
        return _Ok(summary: summary, onOpen: onOpen);
    }
  }
}

class _Ok extends StatelessWidget {
  const _Ok({required this.summary, required this.onOpen});
  final ShelfSummary summary;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final look = ShelfLook.of(summary.type);
    final a = look.accent;
    final nb = summary.bookCount, nh = summary.handbookCount;
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: a.tint, borderRadius: BorderRadius.circular(14)),
                child: Icon(look.icon, color: a.main, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(summary.ref.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GbText.rowTitle.copyWith(fontSize: 18)),
                  const SizedBox(height: 2),
                  Text('Type · ${summary.type?.name ?? 'No details'}',
                      style: GbText.rowSub.copyWith(fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
            ]),
            if (summary.books.isNotEmpty) ...[
              const SizedBox(height: 14),
              ShelfSpines(books: summary.books, accent: a),
            ] else
              const SizedBox(height: 10),
            const SizedBox(height: 8),
            Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontWeight: FontWeight.w600), children: [
              if (nb == 0 && nh == 0)
                const TextSpan(text: 'No books yet', style: TextStyle(color: GbColors.muted)),
              if (nb > 0) TextSpan(text: '$nb ${nb == 1 ? 'book' : 'books'}', style: TextStyle(color: a.main)),
              if (nb > 0 && nh > 0) const TextSpan(text: ' · ', style: TextStyle(color: GbColors.muted)),
              if (nh > 0)
                TextSpan(text: '$nh ${nh == 1 ? 'handbook' : 'handbooks'}', style: const TextStyle(color: GbColors.handbook)),
            ])),
          ]),
        ),
      ),
    );
  }
}

class _Broken extends StatelessWidget {
  const _Broken({required this.summary, required this.onOpen});
  final ShelfSummary summary;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: GbColors.danger),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(summary.ref.name, style: GbText.rowTitle.copyWith(fontSize: 18)),
                  Text("A file in this shelf can't be read", style: GbText.rowSub.copyWith(color: GbColors.danger)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// "Folder not found" (board `MainMissing`): nothing was deleted.
class _Missing extends StatelessWidget {
  const _Missing({required this.summary, required this.onChooseAgain});
  final ShelfSummary summary;
  final VoidCallback onChooseAgain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF4A2B2B)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: const Color(0xFF3A1F1F), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.folder_off_outlined, color: GbColors.danger, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(summary.ref.name, style: GbText.rowTitle.copyWith(fontSize: 18)),
              const SizedBox(height: 2),
              Text('Folder not found', style: GbText.rowSub.copyWith(fontSize: 13, color: GbColors.danger, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Text(displayPath(summary.ref.uri), style: GbText.mono.copyWith(fontSize: 12, color: GbColors.muted)),
        const SizedBox(height: 8),
        const Text('The folder was moved or renamed, or the app lost access to it. Nothing was deleted.', style: GbText.body),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onChooseAgain,
            style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              side: const BorderSide(color: GbColors.dashed),
              foregroundColor: GbColors.text,
            ),
            child: Text('Choose the folder again', style: GbText.button.copyWith(color: GbColors.text)),
          ),
        ),
      ]),
    );
  }
}

