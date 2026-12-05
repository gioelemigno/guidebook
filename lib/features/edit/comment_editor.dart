import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../common/shelf_ctx.dart';
import '../../data/data.dart';
import 'link_picker_screen.dart';

/// The comment box with its Markdown buttons (bold, italic, list, code, link),
/// boards `Editor` and `SubstepEditor`. The text stays plain Markdown.
class CommentEditor extends StatelessWidget {
  const CommentEditor({super.key, required this.ctx, required this.book, required this.where, required this.controller, required this.onChanged});
  final ShelfCtx ctx;
  final String book;

  /// "substep 2a.2": named in the link picker.
  final String where;
  final TextEditingController controller;
  final VoidCallback onChanged;

  TextSelection get _sel {
    final s = controller.selection;
    return s.isValid ? s : TextSelection.collapsed(offset: controller.text.length);
  }

  void _replace(int start, int end, String text, {int? cursor}) {
    final t = controller.text;
    controller.value = TextEditingValue(
      text: t.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: cursor ?? start + text.length),
    );
    onChanged();
  }

  /// `**bold**`, `*italic*`: wraps the selection; with nothing selected puts
  /// the cursor between the marks.
  void _wrap(String mark) {
    final s = _sel;
    final inner = controller.text.substring(s.start, s.end);
    _replace(s.start, s.end, '$mark$inner$mark', cursor: s.start + mark.length + inner.length);
  }

  /// "- " at the start of every selected line.
  void _list() {
    final t = controller.text;
    final s = _sel;
    final from = t.lastIndexOf('\n', (s.start - 1).clamp(0, t.length)) + 1;
    final to = s.end;
    final block = t.substring(from, to);
    final out = block.split('\n').map((l) => l.startsWith('- ') ? l : '- $l').join('\n');
    _replace(from, to, out);
  }

  /// One line selected or none: `code`. Several lines: a fenced block.
  void _code() {
    final s = _sel;
    final inner = controller.text.substring(s.start, s.end);
    if (inner.contains('\n')) {
      _replace(s.start, s.end, '```\n$inner\n```');
    } else {
      _wrap('`');
    }
  }

  Future<void> _link(BuildContext context) async {
    final s = _sel;
    final selected = controller.text.substring(s.start, s.end);
    final link = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => LinkPickerScreen(ctx: ctx, book: book, where: where, selectedText: selected),
    ));
    if (link != null) _replace(s.start, s.end, link);
  }

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    Widget btn(String label, IconData icon, VoidCallback onTap, {Color? color}) => IconButton(
          tooltip: label,
          onPressed: onTap,
          icon: Icon(icon, size: 21, color: color ?? GbColors.text),
        );
    return Container(
      decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(children: [
            btn('Bold', Icons.format_bold_rounded, () => _wrap('**')),
            btn('Italic', Icons.format_italic_rounded, () => _wrap('*')),
            btn('List', Icons.format_list_bulleted_rounded, _list),
            btn('Code', Icons.code_rounded, _code),
            btn('Link', Icons.link_rounded, () => _link(context), color: GbColors.handbook),
          ]),
        ),
        const Divider(height: 1, color: GbColors.divider),
        TextField(
          key: const Key('comment'),
          controller: controller,
          onChanged: (_) => onChanged(),
          minLines: 6,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          style: GbText.mono.copyWith(fontSize: 14, color: GbColors.text, height: 1.55),
          cursorColor: a.main,
          decoration: const InputDecoration(
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.all(16),
          ),
        ),
      ]),
    );
  }
}

/// "References · 2": links found in the comment, read-only (the list is
/// derived from the text; to change it, change the links).
class ReferencesSummary extends StatelessWidget {
  const ReferencesSummary({super.key, required this.ctx, required this.book, required this.chapter, required this.text});
  final ShelfCtx ctx;
  final String book, chapter, text;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Reference>>(
      key: ValueKey(text),
      future: ctx.repo.referencesInText(book, chapter, text),
      builder: (context, snap) {
        final refs = snap.data ?? const <Reference>[];
        if (refs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.menu_book_outlined, color: GbColors.muted, size: 22)),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('References · 0', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: GbColors.text)),
                  SizedBox(height: 2),
                  Text('Nothing cited yet. Use the link button in the comment to cite a handbook, chapter or step.', style: GbText.rowSub),
                ]),
              ),
            ]),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text('REFERENCES · ${refs.length}', style: GbText.sectionLabel.copyWith(color: GbColors.muted)),
              const Spacer(),
              const Text('Read-only · from the links above', style: GbText.rowSub),
            ]),
          ),
          for (final r in refs)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: r.missing ? Colors.transparent : GbColors.handbookTint, borderRadius: BorderRadius.circular(16), border: r.missing ? Border.all(color: GbColors.danger.withValues(alpha: 0.4)) : null),
              child: Row(children: [
                Icon(r.missing ? Icons.warning_amber_rounded : Icons.menu_book_outlined, color: r.missing ? GbColors.danger : GbColors.handbook, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.chapter ?? r.book, style: GbText.rowTitle.copyWith(fontSize: 15)),
                    Text(r.missing ? 'Not found in this bookshelf' : r.raw, maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.mono.copyWith(fontSize: 11, color: r.missing ? GbColors.danger : GbColors.handbook)),
                  ]),
                ),
              ]),
            ),
        ]);
      },
    );
  }
}
