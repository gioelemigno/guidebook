import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../common/open_link.dart';
import '../common/shelf_ctx.dart';

/// The text back button of a handbook opened from a step: "< Back to ESP32,
/// Setup 2a.2" (the accepted exception to the arrow-only back button).
class BackLabelButton extends StatelessWidget {
  const BackLabelButton({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Flexible(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).maybePop(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              const SizedBox(width: 10),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
            ]),
          ),
        ),
      );
}

/// One row of "Linked from": "ESP32 · Setup" and "Step 2a.2". Tap opens the chapter.
class LinkedFromRow extends StatelessWidget {
  const LinkedFromRow({super.key, required this.ctx, required this.link});
  final ShelfCtx ctx;
  final LinkedFrom link;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => openReference(
              context, ctx, Reference(text: '', kind: LinkKind.chapter, book: link.book, chapter: link.chapter, missing: false, raw: '')),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(child: Text('${link.book} · ${link.chapter}', style: const TextStyle(fontSize: 14))),
              Text('Step ${link.stepLabel}', style: GbText.rowSub.copyWith(fontSize: 13)),
            ]),
          ),
        ),
      ),
    );
  }
}
