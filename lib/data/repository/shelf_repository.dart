import 'dart:typed_data';

import '../format/book_codec.dart';
import '../format/chapter_codec.dart';
import '../format/chapter_ops.dart';
import '../format/format_problem.dart';
import '../format/links.dart';
import '../format/names.dart';
import '../format/paths.dart';
import '../format/type_codec.dart';
import '../drawings/drawing_store.dart';
import '../model/model.dart';
import '../progress/progress_store.dart';
import '../storage/shelf_storage.dart';

/// A link found in a step, resolved inside the shelf ("References · N").
class Reference {
  const Reference({
    required this.text,
    required this.kind,
    required this.book,
    this.chapter,
    this.anchor,
    required this.missing,
    required this.raw,
  });
  final String text;
  final LinkKind kind;
  final String book;
  final String? chapter;
  final String? anchor;

  /// The target cannot be found (edited outside): shown as "missing".
  final bool missing;
  final String raw;
}

/// A book or handbook and its chapters, for the link picker.
class LinkTarget {
  const LinkTarget(this.book, this.handbook, this.chapters);
  final String book;
  final bool handbook;
  final List<String> chapters;
}

/// One place that links to a handbook ("Linked from" on a handbook).
class LinkedFrom {
  const LinkedFrom(this.book, this.chapter, this.stepLabel);
  final String book;
  final String chapter;

  /// The step ("2a") or substep ("2a.2") whose text holds the link.
  final String stepLabel;
}

/// All operations on ONE shelf folder. [storage] is rooted at the shelf
/// (FORMAT.md section 1). No UI and no Flutter here: screens call this class
/// through the providers in `features/`.
///
/// Rules it keeps (FORMAT.md): names are validated; a file that cannot be read
/// throws [FormatProblem] and is never written; unknown content survives; on
/// rename/renumber/retitle the links of the whole shelf and the progress marks
/// follow.
class ShelfRepository {
  ShelfRepository(this.storage, {required this.progress, required this.shelfKey, DrawingStore? drawings})
      : drawings = drawings ?? MemoryDrawingStore();

  final ShelfStorage storage;
  final ProgressStore progress;

  /// Originals and strokes of drawn pictures (private to the app).
  final DrawingStore drawings;

  /// Opaque id used as the progress key (the shelf folder URI or path).
  final String shelfKey;

  static const typeFile = '.guidebook/type.yaml';
  static const bookFile = '_book.md';
  static const mediaDir = 'media';

  // ------------------------------------------------------------ shelf type

  /// The copy of the type kept in the shelf. A shelf without it uses
  /// [ShelfType.none].
  Future<ShelfType> loadType() async {
    if (!await storage.exists(typeFile)) return ShelfType.none;
    return TypeCodec.parse(await _read(typeFile), file: typeFile);
  }

  Future<void> saveType(ShelfType t) => storage.writeText(typeFile, TypeCodec.write(t));

  // ----------------------------------------------------------------- books

  /// Folders that hold a `_book.md` or at least one `.md` file, sorted by name.
  Future<List<BookSummary>> listBooks() async {
    final out = <BookSummary>[];
    for (final e in await storage.list('')) {
      if (!e.isDir || e.name.startsWith('.')) continue;
      final files = await storage.list(e.name);
      final hasBook = files.any((f) => !f.isDir && f.name == bookFile);
      final hasMd = files.any((f) => !f.isDir && f.name.endsWith('.md'));
      if (!hasBook && !hasMd) continue;
      var handbook = false;
      if (hasBook) {
        try {
          handbook = (await loadBookMeta(e.name)).handbook;
        } on FormatProblem {
          // A broken _book.md still lists; opening it shows the error window.
        }
      }
      out.add(BookSummary(name: e.name, handbook: handbook));
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Reads `_book.md`. A folder without one has no details (created at the
  /// first edit).
  Future<BookMeta> loadBookMeta(String book) async {
    final path = P.join(book, bookFile);
    if (!await storage.exists(path)) return const BookMeta();
    return BookCodec.parse(await _read(path), file: path);
  }

  Future<void> saveBookMeta(String book, BookMeta meta) async {
    final path = P.join(book, bookFile);
    final existing = await storage.exists(path) ? await _read(path) : null;
    final files = await _chapterFiles(book);
    // A listed name with no file is removed at the next save.
    final clean = meta.copyWith(chapters: meta.chapters.where(files.contains).toList());
    await storage.writeText(path, BookCodec.write(clean, existing: existing, file: path));
  }

  /// Creates a book or handbook folder with its `_book.md`. [intro] is the
  /// text of a handbook's landing page; [cover] a photo already read from the
  /// gallery or camera (JPEG or PNG bytes, [coverExt] without the dot);
  /// [chapters] are the standard chapters to start with (name and description,
  /// the description becomes the chapter's introduction).
  Future<void> createBook(
    String name, {
    bool handbook = false,
    Map<String, String> details = const {},
    String intro = '',
    Uint8List? cover,
    String coverExt = 'jpg',
    List<StandardChapter> chapters = const [],
  }) async {
    _check(Names.validate(name, existing: (await listBooks()).map((b) => b.name)));
    await storage.createDir(name);
    final coverPath = cover == null ? null : await addMedia(name, cover, video: false, ext: coverExt);
    await saveBookMeta(name, BookMeta(handbook: handbook, details: details, intro: intro, cover: coverPath));
    for (final c in chapters) {
      await createChapter(name, c.name, chapter: Chapter(intro: c.description));
    }
  }

  Future<void> renameBook(String from, String to) async {
    _check(Names.validate(to, existing: (await listBooks()).map((b) => b.name), except: from));
    if (from == to) return;
    await _rewriteShelfLinks(
      newFileLocation: (f) => P.moveUnder(f, from, to) ?? f,
      retarget: (path, anchor) {
        final n = P.moveUnder(path, from, to);
        return n == null ? null : (n, anchor);
      },
    );
    await storage.move(from, to);
    await progress.renameBook(shelfKey, from, to);
    await drawings.renameBook(shelfKey, from, to);
  }

  Future<void> deleteBook(String name) async {
    await storage.delete(name);
    await progress.deleteBook(shelfKey, name);
    await drawings.deleteBook(shelfKey, name);
  }

  // -------------------------------------------------------------- chapters

  /// Chapter names in display order: `chapters:` first, then files not listed,
  /// alphabetically (FORMAT.md section 3). Listed names with no file are skipped.
  Future<List<String>> chapterNames(String book) async {
    final files = await _chapterFiles(book);
    final meta = await loadBookMeta(book);
    final listed = meta.chapters.where(files.contains).toList();
    final rest = files.where((f) => !listed.contains(f)).toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return [...listed, ...rest];
  }

  Future<Chapter> loadChapter(String book, String chapter) async =>
      ChapterCodec.parse(await _read(_chapterPath(book, chapter)));

  Future<void> createChapter(String book, String name, {Chapter chapter = const Chapter()}) async {
    _check(Names.validate(name, existing: await _chapterFiles(book)));
    await storage.writeText(_chapterPath(book, name), ChapterCodec.write(chapter));
    final meta = await loadBookMeta(book);
    final order = await chapterNames(book);
    await saveBookMeta(book, meta.copyWith(chapters: order));
  }

  /// Saves an edited chapter. [before] is the chapter as loaded; with it the
  /// app moves links (`#anchor`) and progress marks along with renumbered or
  /// retitled steps and deletes media only the removed steps used.
  Future<void> saveChapter(String book, String name, Chapter after, {Chapter? before}) async {
    final path = _chapterPath(book, name);
    await storage.writeText(path, ChapterCodec.write(after));
    if (before == null) return;

    final edit = ChapterOps.diff(before, after);
    if (edit.headingMap.isNotEmpty) {
      await _rewriteShelfLinks(
        retarget: (p, anchor) {
          if (p != path || anchor == null) return null;
          final n = edit.headingMap[anchor];
          return n == null ? null : (p, n);
        },
      );
    }
    final keptIds = {
      for (final s in after.steps) ...[s.id, for (final u in s.substeps) u.id]
    };
    final removed = <String>{};
    for (final s in before.steps) {
      if (!keptIds.contains(s.id)) removed.add(s.label);
      for (final u in s.substeps) {
        if (!keptIds.contains(u.id)) removed.add(s.substepLabel(u));
      }
    }
    // A removed step whose label is reused by another step after renumbering
    // must not hand its mark to it: drop removed marks first.
    await progress.remapLabels(shelfKey, book, name, edit.labelMap, removed);
    await _deleteUnusedMedia(book, name, before, after);
  }

  Future<void> reorderChapters(String book, List<String> order) async {
    final meta = await loadBookMeta(book);
    await saveBookMeta(book, meta.copyWith(chapters: order));
  }

  Future<void> renameChapter(String book, String from, String to) async {
    _check(Names.validate(to, existing: await _chapterFiles(book), except: from));
    if (from == to) return;
    final oldP = _chapterPath(book, from), newP = _chapterPath(book, to);
    await _rewriteShelfLinks(
      newFileLocation: (f) => f == oldP ? newP : f,
      retarget: (p, a) => p == oldP ? (newP, a) : null,
    );
    final order = await chapterNames(book); // display order before the move
    await storage.move(oldP, newP);
    final meta = await loadBookMeta(book);
    await saveBookMeta(
        book, meta.copyWith(chapters: [for (final c in order) c == from ? to : c]));
    await progress.renameChapter(shelfKey, book, from, to);
  }

  /// "Reset progress" of a chapter: clears its done marks and chosen ways.
  /// Nothing in the shelf folder changes.
  /// The shelf type renamed step fields ([renames]: old -> new): rewrites the
  /// rows of every book and handbook of the shelf. Only chapters that have such
  /// a row are written; a file that cannot be read is left as it is.
  /// Returns how many chapters changed.
  Future<int> renameStepFields(Map<String, String> renames) async {
    if (renames.isEmpty) return 0;
    var n = 0;
    for (final b in await listBooks()) {
      for (final name in await _chapterFiles(b.name)) {
        try {
          final before = await loadChapter(b.name, name);
          final after = ChapterOps.renameStepFields(before, renames);
          if (!identical(after, before) && ChapterCodec.write(after) != ChapterCodec.write(before)) {
            await storage.writeText(_chapterPath(b.name, name), ChapterCodec.write(after));
            n++;
          }
        } on FormatProblem {
          continue;
        }
      }
    }
    return n;
  }

  Future<void> resetChapterProgress(String book, String chapter) =>
      progress.deleteChapter(shelfKey, book, chapter);

  Future<void> deleteChapter(String book, String name) async {
    final chapter = await loadChapter(book, name);
    await storage.delete(_chapterPath(book, name));
    for (final m in chapter.mediaPaths) {
      await _deleteMediaIfUnused(book, m);
    }
    final meta = await loadBookMeta(book);
    await saveBookMeta(book, meta);
    await progress.deleteChapter(shelfKey, book, name);
  }

  // ----------------------------------------------------------------- media

  /// Next free name `img-0001.jpg` / `vid-0001.mp4` (FORMAT.md section 7). The
  /// counter is per book and never reuses a name that exists.
  Future<String> nextMediaName(String book, {required bool video, String? ext}) async {
    final prefix = video ? 'vid' : 'img';
    final e = (ext ?? (video ? 'mp4' : 'jpg')).toLowerCase().replaceAll('.', '');
    var max = 0;
    final dir = P.join(book, mediaDir);
    if (await storage.exists(dir)) {
      final re = RegExp('^${video ? 'vid' : 'img'}-(\\d+)\\.');
      for (final f in await storage.list(dir)) {
        final m = re.firstMatch(f.name);
        if (m != null) {
          final n = int.parse(m.group(1)!);
          if (n > max) max = n;
        }
      }
    }
    return '$prefix-${(max + 1).toString().padLeft(4, '0')}.$e';
  }

  /// Copies a photo or video into the book; returns the path to write in the
  /// chapter (`media/img-0001.jpg`).
  Future<String> addMedia(String book, Uint8List data, {required bool video, String? ext}) async {
    final name = await nextMediaName(book, video: video, ext: ext);
    await storage.writeBytes(P.joinAll([book, mediaDir, name]), data);
    return '$mediaDir/$name';
  }

  /// Replaces the picture of a media item with [data] (a saved drawing). The
  /// name and the step text stay as they are.
  Future<void> replaceMedia(String book, String mediaPath, Uint8List data) =>
      storage.writeBytes(P.join(book, mediaPath), data);

  /// Removes a media file that was added but never saved in a chapter
  /// (an edit that was cancelled). Files a chapter still uses are kept.
  Future<void> discardMedia(String book, String mediaPath) => _deleteMediaIfUnused(book, mediaPath);

  /// Size in bytes of a media file, or null when it is not there.
  Future<int?> mediaSize(String book, MediaRef m) async {
    final dir = P.dirname(mediaPath(book, m));
    final name = P.basename(mediaPath(book, m));
    if (!await storage.exists(dir)) return null;
    for (final e in await storage.list(dir)) {
      if (e.name == name) return e.size;
    }
    return null;
  }

  // ------------------------------------------------------------ link picker

  /// Everything a step can cite: handbooks first, then books, each with its
  /// chapters ("Insert a link", board `Picker`). Books that cannot be read
  /// are left out.
  Future<List<LinkTarget>> linkTargets() async {
    final out = <LinkTarget>[];
    for (final b in await listBooks()) {
      try {
        out.add(LinkTarget(b.name, b.handbook, await chapterNames(b.name)));
      } on FormatProblem {
        continue;
      }
    }
    out.sort((a, b) => a.handbook == b.handbook ? 0 : (a.handbook ? -1 : 1));
    return out;
  }

  /// The Markdown link to a book (`_book.md`) or one of its chapters, written
  /// the way FORMAT.md section 5 asks: relative to the chapter that holds it.
  String linkTo({required String fromBook, required String book, String? chapter, required String text}) {
    final target = chapter == null ? P.join(book, bookFile) : P.join(book, '$chapter.md');
    return '[$text](${P.encodePath(P.relative(fromBook, target))})';
  }

  // ------------------------------------------------------------ references

  /// Links in the text of step [stepLabel] (and its substeps), for the
  /// "References · N" row. Derived by scanning; there is no separate list.
  Future<List<Reference>> references(String book, String chapter, String stepLabel) async {
    final c = await loadChapter(book, chapter);
    final texts = <String>[];
    for (final s in c.steps) {
      if (s.label != stepLabel) continue;
      texts.add(s.comment);
      for (final u in s.substeps) {
        texts.add(u.comment);
      }
    }
    final from = _chapterPath(book, chapter);
    final out = <Reference>[];
    for (final t in texts) {
      for (final l in LinkScanner.scan(t)) {
        if (l.isExternal) continue;
        final r = await _resolve(from, l);
        if (r != null) out.add(r);
      }
    }
    return out;
  }

  /// The links of one piece of text (a step or substep comment), resolved
  /// inside the shelf. External links are left out.
  Future<List<Reference>> referencesInText(String book, String chapter, String text) async {
    final from = _chapterPath(book, chapter);
    final out = <Reference>[];
    for (final l in LinkScanner.scan(text)) {
      if (l.isExternal) continue;
      final r = await _resolve(from, l);
      if (r != null) out.add(r);
    }
    return out;
  }

  /// Resolves one link target written in [chapter] of [book] (a tap on a link
  /// in the text). Null when it is not a link to a book or chapter.
  Future<Reference?> resolveLink(String book, String chapter, String raw) =>
      _resolve(_chapterPath(book, chapter), LinkMatch('', raw, 0, raw.length));

  /// Path of a media item of a chapter of [book], from the shelf root.
  String mediaPath(String book, MediaRef m) => P.normalize(P.join(book, m.path)) ?? m.path;

  /// The bytes of a photo or video of [book]. Throws [StorageUnavailable]
  /// when the file is not there.
  Future<Uint8List> readMedia(String book, MediaRef m) => storage.readBytes(mediaPath(book, m));

  /// Number of chapters of [book] (for "3 chapters").
  Future<int> chapterCount(String book) async => (await chapterNames(book)).length;

  /// Whether [book] is a handbook.
  Future<bool> isHandbook(String book) async => (await loadBookMeta(book)).handbook;

  /// Who links to handbook [handbook] ("Linked from"): one entry per step or
  /// substep whose text cites any file of that handbook.
  Future<List<LinkedFrom>> linkedFrom(String handbook) =>
      _scanLinks((p) => P.isUnder(p, handbook), skip: (b, _) => b == handbook);

  /// Who links to one chapter of [book] ("Linked from" on a handbook chapter).
  Future<List<LinkedFrom>> linkedFromChapter(String book, String chapter) {
    final target = P.join(book, '$chapter.md');
    return _scanLinks((p) => p == target, skip: (b, c) => b == book && c == chapter);
  }

  Future<List<LinkedFrom>> _scanLinks(bool Function(String path) match,
      {required bool Function(String book, String chapter) skip}) async {
    final out = <LinkedFrom>[];
    for (final b in await listBooks()) {
      List<String> names;
      try {
        names = await chapterNames(b.name);
      } on FormatProblem {
        continue; // a book with a broken _book.md cannot be scanned
      }
      for (final ch in names) {
        if (skip(b.name, ch)) continue;
        final from = _chapterPath(b.name, ch);
        final c = await loadChapter(b.name, ch);
        bool hits(String text) => LinkScanner.scan(text).any((l) {
              if (l.isExternal) return false;
              final p = P.normalize(P.join(P.dirname(from), l.pathPart));
              return p != null && match(p);
            });
        for (final s in c.steps) {
          if (hits(s.comment)) out.add(LinkedFrom(b.name, ch, s.label));
          for (final u in s.substeps) {
            if (hits(u.comment)) out.add(LinkedFrom(b.name, ch, s.substepLabel(u)));
          }
        }
      }
    }
    return out;
  }

  /// After an outside edit: drops marks of steps that no longer exist
  /// (FORMAT.md section 9).
  Future<void> reconcileProgress(String book, String chapter) async {
    final c = await loadChapter(book, chapter);
    final valid = {
      for (final s in c.steps) ...[s.label, for (final u in s.substeps) s.substepLabel(u)]
    };
    await progress.retainOnly(shelfKey, book, chapter, valid);
  }

  // --------------------------------------------------------------- private

  String _chapterPath(String book, String chapter) => P.join(book, '$chapter.md');

  Future<List<String>> _chapterFiles(String book) async {
    if (!await storage.exists(book)) return [];
    return [
      for (final e in await storage.list(book))
        if (!e.isDir && e.name.endsWith('.md') && e.name != bookFile && !e.name.startsWith('.'))
          e.name.substring(0, e.name.length - 3)
    ];
  }

  Future<String> _read(String path) async {
    try {
      return await storage.readText(path);
    } on FormatException {
      throw FormatProblem(file: path, message: 'The file is not valid UTF-8 text');
    }
  }

  void _check(NameProblem? p) {
    if (p != null) throw NameException(p);
  }

  Future<Reference?> _resolve(String fromFile, LinkMatch l) async {
    final pathPart = l.pathPart;
    final resolved = pathPart.isEmpty ? fromFile : P.normalize(P.join(P.dirname(fromFile), pathPart));
    if (resolved == null) return null;
    final kind = LinkScanner.kindOf(resolved, l.anchor);
    if (kind == LinkKind.other) return null;
    final parts = P.split(resolved);
    final book = parts.first;
    final exists = await storage.exists(resolved);
    var missing = !exists;
    String? chapter;
    if (kind != LinkKind.handbook && exists) {
      chapter = P.basename(resolved).replaceAll(RegExp(r'\.md$'), '');
      if (kind == LinkKind.step) {
        final c = ChapterCodec.parse(await _read(resolved));
        missing = !c.steps.any((s) =>
            s.heading == l.anchor || s.substeps.any((u) => s.substepHeading(u) == l.anchor));
      }
    } else if (kind != LinkKind.handbook) {
      chapter = P.basename(resolved).replaceAll(RegExp(r'\.md$'), '');
    }
    return Reference(
        text: l.text, kind: kind, book: book, chapter: chapter, anchor: l.anchor, missing: missing, raw: l.raw);
  }

  /// Rewrites the links of every Markdown file in the shelf, writing only the
  /// files that changed. [newFileLocation] says where a file will live after
  /// the operation (book rename); the text is written at its CURRENT path, the
  /// caller then moves the folder.
  Future<void> _rewriteShelfLinks({
    String Function(String file)? newFileLocation,
    required (String, String?)? Function(String path, String? anchor) retarget,
  }) async {
    for (final f in await storage.listFilesRecursive('')) {
      if (!f.endsWith('.md') || f.startsWith('.guidebook/')) continue;
      final text = await storage.readText(f);
      final out = LinkScanner.rewrite(text,
          fromFileOld: f, fromFileNew: newFileLocation?.call(f) ?? f, retarget: retarget);
      if (out != text) await storage.writeText(f, out);
    }
  }

  Future<void> _deleteUnusedMedia(String book, String chapter, Chapter before, Chapter after) async {
    final still = after.mediaPaths.toSet();
    for (final m in before.mediaPaths.toSet()) {
      if (!still.contains(m)) await _deleteMediaIfUnused(book, m, exceptChapter: chapter);
    }
  }

  /// Deletes `book/media/x` unless another chapter (or the cover) still uses it.
  Future<void> _deleteMediaIfUnused(String book, String mediaPath, {String? exceptChapter}) async {
    final meta = await loadBookMeta(book);
    if (meta.cover == mediaPath) return;
    for (final ch in await _chapterFiles(book)) {
      if (ch == exceptChapter) continue;
      final c = await loadChapter(book, ch);
      if (c.mediaPaths.contains(mediaPath)) return;
    }
    await storage.delete(P.join(book, mediaPath));
    await drawings.delete(shelfKey, book, mediaPath);
  }
}

/// A name was refused (FORMAT.md section 2). [problem].message is the text for
/// the field.
class NameException implements Exception {
  NameException(this.problem);
  final NameProblem problem;
  @override
  String toString() => 'NameException(${problem.message})';
}
