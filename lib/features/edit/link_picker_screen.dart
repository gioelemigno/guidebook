import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_ctx.dart';
import '../create/new_book_screen.dart';

/// "Insert a link" (board `Picker`): choose a handbook (or book) and, when the
/// reader should land on one chapter, that chapter. Resolves to the Markdown
/// link to insert at the cursor, or null.
class LinkPickerScreen extends StatefulWidget {
  const LinkPickerScreen({super.key, required this.ctx, required this.book, required this.where, this.selectedText = ''});
  final ShelfCtx ctx;

  /// The book whose chapter holds the link (links are written relative to it).
  final String book;

  /// "substep 2a.2": the place named in the subtitle.
  final String where;

  /// Text selected in the comment; becomes the link text when there is some.
  final String selectedText;

  @override
  State<LinkPickerScreen> createState() => _State();
}

class _State extends State<LinkPickerScreen> {
  final _search = TextEditingController();
  String? _book;
  String? _chapter; // null = whole book
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _text(LinkTarget t) {
    final s = widget.selectedText.trim();
    if (s.isNotEmpty && !s.contains('\n')) return s;
    return _chapter ?? t.book;
  }

  String _link(LinkTarget t) => widget.ctx.repo.linkTo(fromBook: widget.book, book: t.book, chapter: _chapter, text: _text(t));

  @override
  Widget build(BuildContext context) {
    final blue = GbAccent.handbook;
    return widget.ctx.look(handbook: true).scope(Builder(builder: (context) {
      return Scaffold(
        body: SafeArea(
          child: Loader<List<LinkTarget>>(
            load: widget.ctx.repo.linkTargets,
            builder: (context, all, reload) {
              final q = _query.trim().toLowerCase();
              // The board lists handbooks; links to a step or a chapter of an
              // ordinary book can still be typed in the comment by hand.
              final shown = [
                for (final t in all)
                  if (t.handbook && (q.isEmpty || t.book.toLowerCase().contains(q) || t.chapters.any((c) => c.toLowerCase().contains(q)))) t
              ];
              LinkTarget? chosen;
              for (final t in all) {
                if (t.book == _book && t.handbook) chosen = t;
              }
              return Column(children: [
                const FormTopBar(title: 'Insert a link'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Align(alignment: Alignment.centerLeft, child: Text('Goes at the cursor in the comment of ${widget.where}', style: GbText.rowSub)),
                ),
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(fontSize: 16, color: GbColors.text),
                      cursorColor: blue.main,
                      decoration: InputDecoration(
                        hintText: 'Search handbooks and chapters',
                        hintStyle: const TextStyle(color: GbColors.muted),
                        prefixIcon: const Icon(Icons.search_rounded, color: GbColors.muted),
                        filled: true,
                        fillColor: GbColors.card,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (shown.isEmpty)
                      const Padding(padding: EdgeInsets.all(20), child: Text('No handbook or chapter matches.', style: GbText.body)),
                    for (final t in shown)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TargetCard(
                          target: t,
                          selected: _book == t.book,
                          chapter: _book == t.book ? _chapter : null,
                          onSelect: () => setState(() {
                            _book = t.book;
                            _chapter = null;
                          }),
                          onChapter: (c) => setState(() {
                            _book = t.book;
                            _chapter = c;
                          }),
                        ),
                      ),
                    if (chosen != null)
                      Container(
                        margin: const EdgeInsets.only(top: 4, bottom: 10),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: GbColors.infoCard, borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('WILL INSERT', style: GbText.sectionLabel),
                          const SizedBox(height: 6),
                          Text(_link(chosen), key: const Key('will-insert'), style: GbText.mono.copyWith(fontSize: 13, color: GbColors.text)),
                          const SizedBox(height: 6),
                          Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontSize: 13), children: const [
                            TextSpan(text: 'Pick the '),
                            TextSpan(text: 'whole handbook', style: TextStyle(fontWeight: FontWeight.w700, color: GbColors.text)),
                            TextSpan(text: ' when readers must choose, or '),
                            TextSpan(text: 'one chapter', style: TextStyle(fontWeight: FontWeight.w700, color: GbColors.text)),
                            TextSpan(text: ' to land on it.'),
                          ])),
                        ]),
                      ),
                    DashedAddButton(
                      label: 'Create a new handbook',
                      icon: Icons.add_rounded,
                      onPressed: () async {
                        final name = await Navigator.of(context).push<String>(MaterialPageRoute(
                            builder: (_) => NewBookScreen(repo: widget.ctx.repo, shelfName: widget.ctx.shelfName, type: widget.ctx.type, handbook: true)));
                        if (name == null) return;
                        await reload();
                        if (mounted) {
                          setState(() {
                            _book = name;
                            _chapter = null;
                          });
                        }
                      },
                    ),
                  ]),
                ),
                const Divider(height: 1, color: GbColors.divider),
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: SavePill(label: 'Insert link', onPressed: chosen == null ? null : () => Navigator.of(context).pop(_link(chosen!))),
                ),
              ]);
            },
          ),
        ),
      );
    }));
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.target, required this.selected, required this.chapter, required this.onSelect, required this.onChapter});
  final LinkTarget target;
  final bool selected;
  final String? chapter;
  final VoidCallback onSelect;
  final ValueChanged<String?> onChapter;

  @override
  Widget build(BuildContext context) {
    final blue = GbColors.handbook;
    final n = target.chapters.length;
    final kind = target.handbook ? 'Whole handbook · reader picks a chapter' : 'Whole book · reader picks a chapter';
    return Container(
      decoration: BoxDecoration(
        color: selected ? GbColors.handbookTint : GbColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? blue : Colors.transparent, width: 1.5),
      ),
      child: Column(children: [
        InkWell(
          key: Key('target-${target.book}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: target.handbook ? GbColors.handbookStrong : GbColors.card2, borderRadius: BorderRadius.circular(12)),
                child: Icon(target.handbook ? Icons.menu_book_outlined : Icons.book_outlined, color: target.handbook ? blue : GbColors.muted, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(target.book, style: GbText.rowTitle.copyWith(fontSize: 16)),
                  Text(selected ? kind : '$n ${n == 1 ? 'chapter' : 'chapters'}', style: GbText.rowSub.copyWith(fontSize: 12.5)),
                ]),
              ),
              Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? blue : GbColors.dashed, size: 26),
            ]),
          ),
        ),
        if (selected)
          for (final c in target.chapters)
            InkWell(
              key: Key('chapter-$c'),
              onTap: () => onChapter(chapter == c ? null : c),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 0, 16, 0),
                child: SizedBox(
                  height: 44,
                  child: Row(children: [
                    Icon(chapter == c ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: 22, color: chapter == c ? blue : GbColors.dashed),
                    const SizedBox(width: 14),
                    Expanded(child: Text(c, style: const TextStyle(fontSize: 15, color: GbColors.text))),
                  ]),
                ),
              ),
            ),
        if (selected) const SizedBox(height: 6),
      ]),
    );
  }
}
