import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'export_tree.dart';

/// Export (boards `Export`, `ExportNoLinked`): shelf, book or chapter as a
/// folder or a .zip. Progress, original photos and strokes never leave the app.
class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.repo, required this.shelfName, required this.type, this.scope = ExportScope.shelf, this.book, this.chapter});
  final ShelfRepository repo;
  final String shelfName;
  final ShelfType type;
  final ExportScope scope;
  final String? book;
  final String? chapter;

  @override
  State<ExportScreen> createState() => _State();
}

class _State extends State<ExportScreen> {
  late ExportScope _scope = widget.scope;
  String? _book, _chapter;
  bool _include = true;
  bool _busy = false;
  List<BookSummary> _books = const [];
  List<String> _chapters = const [];
  ExportPreview? _preview;
  Object? _error;

  AppServices get _s => AppScope.of(context);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _book = widget.book;
      _chapter = widget.chapter;
      _init();
    }
  }

  Future<void> _init() async {
    try {
      _books = await widget.repo.listBooks();
      _book ??= _books.firstOrNull?.name;
      if (_scope == ExportScope.chapter && _book == null) _scope = ExportScope.shelf;
      await _loadChapters();
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _loadChapters() async {
    final b = _book;
    if (b == null) return;
    _chapters = await widget.repo.chapterNames(b);
    if (_chapter == null || !_chapters.contains(_chapter)) _chapter = _chapters.firstOrNull;
  }

  ExportRequest? get _request {
    if (_scope == ExportScope.book && _book == null) return null;
    if (_scope == ExportScope.chapter && (_book == null || _chapter == null)) return null;
    return ExportRequest(_scope, book: _book, chapter: _chapter, includeHandbooks: _include);
  }

  Future<void> _refresh() async {
    final r = _request;
    if (r == null) {
      if (mounted) setState(() => _preview = null);
      return;
    }
    try {
      final p = await Exporter(widget.repo, shelfName: widget.shelfName).preview(r);
      if (mounted) setState(() => _preview = p);
    } on FormatProblem catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    }
  }

  Future<void> _setScope(ExportScope s) async {
    setState(() => _scope = s);
    await _loadChapters();
    await _refresh();
  }

  Future<void> _export() async {
    final r = _request;
    final p = _preview;
    if (r == null || p == null) return;
    final asZip = await showCardDialog<bool>(context, builder: (ctx) => const _FormatChoice());
    if (asZip == null || !mounted) return;
    final dest = await _s.folders.pickFolder(startAt: 'Documents');
    if (dest == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final files = await Exporter(widget.repo, shelfName: widget.shelfName).build(r);
      final out = _s.storageFactory(dest.uri);
      final base = _safe(p.name);
      String written;
      if (asZip) {
        var name = '$base.zip';
        for (var i = 2; await out.exists(name); i++) {
          name = '$base ($i).zip';
        }
        await out.writeBytes(name, FilePackage.zip(files));
        written = name;
      } else {
        var name = base;
        for (var i = 2; await out.exists(name); i++) {
          name = '$base ($i)';
        }
        await FilePackage.writeTo(out, name, files);
        written = name;
      }
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Exported as $written in ${dest.name}.'), backgroundColor: GbColors.card2, behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        await showNoticeDialog(context, title: "The export didn't finish", message: 'Nothing was changed in your bookshelf. Check that the folder can be written to and try again.');
      }
    }
  }

  static String _safe(String n) => n.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');

  @override
  Widget build(BuildContext context) {
    final look = ShelfLook.of(widget.type);
    return look.scope(Builder(builder: (context) {
      final a = context.accent;
      final p = _preview;
      final handbooks = {for (final b in _books) if (b.handbook) b.name};
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            const FormTopBar(title: 'Export'),
            Expanded(
              child: _error != null
                  ? Padding(padding: const EdgeInsets.all(24), child: Text('This can\'t be exported: ${_error is FormatProblem ? '${(_error as FormatProblem).file}: ${(_error as FormatProblem).message}' : 'the files could not be read.'}', style: GbText.body))
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                      _Segments(scope: _scope, onChanged: _setScope, canBook: _books.isNotEmpty, canChapter: _book != null && _chapters.isNotEmpty),
                      const SizedBox(height: 14),
                      _ItemCard(a: a, scope: _scope, preview: p, shelf: widget.shelfName, books: _books),
                      if (p != null && p.videos > 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
                          child: Text('Videos make the export larger: ${_n(p.videos, 'video')}, ${_mb(p.videoBytes)}.', style: GbText.rowSub),
                        ),
                      if (_scope != ExportScope.shelf) ...[
                        const SizedBox(height: 12),
                        _Pickers(
                          scope: _scope,
                          books: _books,
                          book: _book,
                          chapters: _chapters,
                          chapter: _chapter,
                          onBook: (b) async {
                            setState(() => _book = b);
                            await _loadChapters();
                            await _refresh();
                          },
                          onChapter: (c) async {
                            setState(() => _chapter = c);
                            await _refresh();
                          },
                        ),
                      ],
                      if (_scope != ExportScope.shelf && p != null && (p.linkedHandbooks.isNotEmpty)) ...[
                        const SizedBox(height: 12),
                        _IncludeCard(
                          on: _include,
                          names: p.linkedHandbooks,
                          onChanged: (v) async {
                            setState(() => _include = v);
                            await _refresh();
                          },
                        ),
                        if (!_include && p.missingLinks > 0) ...[
                          const SizedBox(height: 12),
                          _Notice(count: p.missingLinks),
                        ],
                      ],
                      const FormLabel('What you get', padding: EdgeInsets.fromLTRB(4, 22, 0, 8)),
                      if (p != null) TreeBox(lines: exportTree(p, handbooks: handbooks, primary: _scope == ExportScope.shelf ? null : _book)),
                      if (p?.sample != null) ...[
                        const SizedBox(height: 10),
                        _SampleBox(sample: p!.sample!, handbook: _include && p.linkedHandbooks.isNotEmpty ? p.linkedHandbooks.first : null),
                      ],
                      const Padding(
                        padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
                        child: Text('Standard Markdown, opened as it is by Obsidian. Progress stays on the phone. Drawings are baked into the images.', style: GbText.rowSub),
                      ),
                    ]),
            ),
            const Divider(height: 1, color: GbColors.divider),
            Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(label: 'Export folder or .zip', onPressed: _busy || p == null ? null : _export)),
          ]),
        ),
      );
    }));
  }

  static String _n(int n, String noun) => '$n ${n == 1 ? noun : '${noun}s'}';
  static String _mb(int bytes) => '${(bytes / (1024 * 1024)).round()} MB';
}

class _Segments extends StatelessWidget {
  const _Segments({required this.scope, required this.onChanged, required this.canBook, required this.canChapter});
  final ExportScope scope;
  final ValueChanged<ExportScope> onChanged;
  final bool canBook, canChapter;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    Widget seg(ExportScope s, String label, bool enabled) {
      final on = scope == s;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? a.main : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: enabled ? () => onChanged(s) : null,
              child: SizedBox(
                height: 36,
                child: Center(
                  child: Text(label, style: GbText.button.copyWith(fontSize: 14.5, fontWeight: FontWeight.w500, color: on ? a.onMain : (enabled ? GbColors.text : GbColors.muted))),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(24)),
      child: Row(children: [seg(ExportScope.shelf, 'Shelf', true), seg(ExportScope.book, 'Book', canBook), seg(ExportScope.chapter, 'Chapter', canChapter)]),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.a, required this.scope, required this.preview, required this.shelf, required this.books});
  final GbAccent a;
  final ExportScope scope;
  final ExportPreview? preview;
  final String shelf;
  final List<BookSummary> books;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final title = scope == ExportScope.shelf ? shelf : (p?.name ?? '…');
    String line = '';
    if (p != null) {
      final parts = [
        if (scope == ExportScope.shelf) _n(books.where((b) => !b.handbook).length, 'book'),
        if (scope == ExportScope.shelf && books.any((b) => b.handbook)) _n(books.where((b) => b.handbook).length, 'handbook'),
        if (scope != ExportScope.shelf) _n(p.chapters, 'chapter'),
        _n(p.photos, 'photo'),
        _n(p.videos, 'video'),
      ];
      line = parts.join(' · ');
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: a.tint, borderRadius: BorderRadius.circular(14)),
          child: Icon(scope == ExportScope.shelf ? Icons.local_library_outlined : Icons.menu_book_outlined, color: a.main),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.rowTitle.copyWith(fontSize: 18)),
            const SizedBox(height: 2),
            Text(line, style: GbText.rowSub),
          ]),
        ),
      ]),
    );
  }

  static String _n(int n, String noun) => '$n ${n == 1 ? noun : '${noun}s'}';
}

/// Which book, and which chapter, when the export is not the whole shelf.
class _Pickers extends StatelessWidget {
  const _Pickers({required this.scope, required this.books, required this.book, required this.chapters, required this.chapter, required this.onBook, required this.onChapter});
  final ExportScope scope;
  final List<BookSummary> books;
  final String? book;
  final List<String> chapters;
  final String? chapter;
  final ValueChanged<String> onBook;
  final ValueChanged<String> onChapter;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const FormLabel('Which one', padding: EdgeInsets.fromLTRB(4, 4, 0, 8)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in books) GbChoiceChip(label: b.name, selected: b.name == book, onSelected: () => onBook(b.name)),
        ]),
        if (scope == ExportScope.chapter && chapters.isNotEmpty) ...[
          const FormLabel('Chapter', padding: EdgeInsets.fromLTRB(4, 14, 0, 8)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in chapters) GbChoiceChip(label: c, selected: c == chapter, onSelected: () => onChapter(c)),
          ]),
        ],
      ]);
}

class _IncludeCard extends StatelessWidget {
  const _IncludeCard({required this.on, required this.names, required this.onChanged});
  final bool on;
  final List<String> names;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: on,
        child: Material(
          color: on ? GbColors.handbookTint : GbColors.card,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onChanged(!on),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: on ? GbColors.handbook : null,
                    borderRadius: BorderRadius.circular(6),
                    border: on ? null : Border.all(color: GbColors.dashed, width: 2),
                  ),
                  child: on ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF0B1220)) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Include linked handbooks', style: GbText.rowTitle.copyWith(fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(names.join(', '), style: GbText.rowSub.copyWith(fontSize: 13)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: GbColors.handbookTint, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: GbColors.handbook),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(TextSpan(style: GbText.body.copyWith(fontSize: 14, height: 1.45), children: [
              TextSpan(text: '$count ${count == 1 ? 'link points' : 'links point'} to handbooks that aren\'t in this export.', style: const TextStyle(fontWeight: FontWeight.w700, color: GbColors.text)),
              const TextSpan(text: ' They stay in the text and won\'t open on another device. Turn on “Include linked handbooks” to take them along.'),
            ])),
          ),
        ]),
      );
}

class _SampleBox extends StatelessWidget {
  const _SampleBox({required this.sample, required this.handbook});
  final ExportSample sample;
  final String? handbook;

  @override
  Widget build(BuildContext context) {
    TextStyle m(Color c) => GbText.mono.copyWith(fontSize: 13, height: 1.5, color: c);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(sample.file, style: m(GbColors.muted)),
        if (sample.heading.isNotEmpty) Text('## ${sample.heading}', style: m(GbColors.text)),
        Text('[${sample.text}](${sample.raw})', style: m(GbColors.handbook)),
        if (handbook != null) ...[
          const SizedBox(height: 10),
          Text('$handbook/_book.md', style: m(GbColors.muted)),
          Text('handbook: true', style: m(GbColors.text)),
        ],
      ]),
    );
  }
}

/// "Export as": a .zip file or a plain folder.
class _FormatChoice extends StatefulWidget {
  const _FormatChoice();

  @override
  State<_FormatChoice> createState() => _FormatChoiceState();
}

class _FormatChoiceState extends State<_FormatChoice> {
  bool _zip = true;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Export as', style: GbText.formTitle),
        const SizedBox(height: 4),
        const Text('Then choose the folder to put it in.', style: GbText.body),
        const SizedBox(height: 14),
        RadioCard<bool>(value: true, groupValue: _zip, onChanged: (v) => setState(() => _zip = v), title: 'A .zip file', description: 'One file, easy to send or import into another bookshelf.'),
        const SizedBox(height: 8),
        RadioCard<bool>(value: false, groupValue: _zip, onChanged: (v) => setState(() => _zip = v), title: 'A folder', description: 'The plain files, to open in Obsidian or copy as they are.'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: DialogButton(label: 'Cancel', background: GbColors.background, foreground: GbColors.text, border: GbColors.inputBorder, onTap: () => Navigator.of(context).pop())),
          const SizedBox(width: 10),
          Expanded(child: DialogButton(label: 'Choose folder', background: context.accent.main, foreground: context.accent.onMain, onTap: () => Navigator.of(context).pop(_zip))),
        ]),
      ]);
}
