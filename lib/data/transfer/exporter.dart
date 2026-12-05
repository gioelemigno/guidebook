import 'dart:convert';
import 'dart:typed_data';

import '../format/book_codec.dart';
import '../format/chapter_codec.dart';
import '../format/links.dart';
import '../format/paths.dart';
import '../model/model.dart';
import '../repository/shelf_repository.dart';
import 'file_map.dart';

enum ExportScope { shelf, book, chapter }

/// What to export (boards `Export`, `ExportNoLinked`).
class ExportRequest {
  const ExportRequest(this.scope, {this.book, this.chapter, this.includeHandbooks = true});
  final ExportScope scope;

  /// For [ExportScope.book] and [ExportScope.chapter].
  final String? book;
  final String? chapter;
  final bool includeHandbooks;
}

/// The first link to a handbook found in the exported text, shown as an
/// example of what the files look like.
class ExportSample {
  const ExportSample({required this.file, required this.heading, required this.text, required this.raw});
  final String file;
  final String heading;
  final String text;
  final String raw;
}

/// What an export contains, worked out without reading the media.
class ExportPreview {
  const ExportPreview({
    required this.name,
    required this.chapters,
    required this.photos,
    required this.videos,
    required this.videoBytes,
    required this.files,
    required this.linkedHandbooks,
    required this.missingLinks,
    required this.sample,
  });

  /// Name of the zip or folder.
  final String name;
  final int chapters, photos, videos, videoBytes;

  /// Paths in the export, in the order shown by "What you get".
  final List<String> files;

  /// Handbooks the exported text links to (in the export or not).
  final List<String> linkedHandbooks;

  /// Links to handbooks that are not in this export.
  final int missingLinks;
  final ExportSample? sample;
}

/// Builds the files of an export of a shelf, a book or one chapter
/// (FORMAT.md section 10). Progress, original photos and strokes are never
/// part of it: they are not in the shelf folder.
class Exporter {
  Exporter(this.repo, {required this.shelfName});
  final ShelfRepository repo;

  /// Name of the shelf folder (the name of a shelf export).
  final String shelfName;

  static const _videoExt = {'mp4', 'mov', 'webm', 'mkv'};

  Future<ExportPreview> preview(ExportRequest r) async {
    final p = await _plan(r);
    var photos = 0, videos = 0, videoBytes = 0, chapters = 0;
    for (final f in p.primary) {
      final parts = P.split(f);
      if (parts.length >= 3 && parts[1] == ShelfRepository.mediaDir) {
        if (_videoExt.contains(P.basename(f).split('.').last.toLowerCase())) {
          videos++;
          videoBytes += p.sizes[f] ?? 0;
        } else {
          photos++;
        }
      } else if (_isChapterFile(f)) {
        chapters++;
      }
    }
    return ExportPreview(
      name: p.name,
      chapters: chapters,
      photos: photos,
      videos: videos,
      videoBytes: videoBytes,
      files: p.files,
      linkedHandbooks: p.linkedHandbooks,
      missingLinks: r.includeHandbooks ? 0 : p.linkCount,
      sample: p.sample,
    );
  }

  /// The files, with their content, at the paths they have in the export.
  Future<FileMap> build(ExportRequest r) async {
    final p = await _plan(r);
    final out = <String, Uint8List>{};
    for (final f in p.files) {
      final o = p.overrides[f];
      out[f] = o != null ? Uint8List.fromList(utf8.encode(o)) : await repo.storage.readBytes(f);
    }
    return out;
  }

  // ------------------------------------------------------------------ plan

  Future<_Plan> _plan(ExportRequest r) async {
    final storage = repo.storage;
    final sizes = <String, int>{};
    final overrides = <String, String>{};
    final books = {for (final b in await repo.listBooks()) b.name: b.handbook};

    Future<List<String>> filesUnder(String dir) async {
      final out = <String>[];
      Future<void> walk(String d) async {
        for (final e in await storage.list(d)) {
          final path = P.join(d, e.name);
          if (e.isDir) {
            await walk(path);
          } else {
            sizes[path] = e.size;
            out.add(path);
          }
        }
      }

      if (await storage.exists(dir)) await walk(dir);
      return out;
    }

    final primary = <String>[];
    final String name;
    switch (r.scope) {
      case ExportScope.shelf:
        name = shelfName;
        for (final b in books.keys) {
          primary.addAll(await filesUnder(b));
        }
      case ExportScope.book:
        name = r.book!;
        primary.addAll(await filesUnder(r.book!));
      case ExportScope.chapter:
        final book = r.book!, ch = r.chapter!;
        name = '$book - $ch';
        final meta = await repo.loadBookMeta(book);
        final chapter = await repo.loadChapter(book, ch);
        final bookPath = P.join(book, ShelfRepository.bookFile);
        final existing = await storage.exists(bookPath) ? await storage.readText(bookPath) : null;
        overrides[bookPath] = BookCodec.write(meta.copyWith(chapters: [ch]), existing: existing, file: bookPath);
        primary.add(bookPath);
        primary.add(P.join(book, '$ch.md'));
        for (final m in {...chapter.mediaPaths, ?meta.cover}) {
          final path = P.join(book, m);
          if (await storage.exists(path)) {
            primary.add(path);
            await filesUnder(P.dirname(path)); // fills sizes
          }
        }
    }

    // ---- handbooks the text links to
    final linked = <String>[];
    var linkCount = 0;
    ExportSample? sample;
    final handbookFiles = <String, List<String>>{};
    if (r.scope != ExportScope.shelf) {
      final queue = [for (final f in primary) if (_isChapterFile(f)) f];
      final scanned = <String>{};
      while (queue.isNotEmpty) {
        final f = queue.removeAt(0);
        if (!scanned.add(f)) continue;
        final own = P.split(f).first;
        final inPrimary = primary.contains(f);
        final Chapter chapter;
        try {
          chapter = ChapterCodec.parse(await storage.readText(f));
        } catch (_) {
          continue; // a chapter that cannot be read is exported as it is, not scanned
        }
        final texts = <(String, String)>[
          ('', chapter.intro),
          for (final s in chapter.steps) ...[(s.heading, s.comment), for (final u in s.substeps) (s.heading, u.comment)],
        ];
        for (final (heading, text) in texts) {
          for (final l in LinkScanner.scan(text)) {
            if (l.isExternal) continue;
            final resolved = P.normalize(P.join(P.dirname(f), l.pathPart));
            if (resolved == null) continue;
            final target = P.split(resolved).first;
            if (target == own || books[target] != true) continue;
            if (inPrimary) {
              linkCount++;
              if (!linked.contains(target)) linked.add(target);
              sample ??= ExportSample(file: P.basename(f), heading: heading, text: l.text, raw: l.raw);
            }
            if (r.includeHandbooks && !handbookFiles.containsKey(target)) {
              final files = await filesUnder(target);
              handbookFiles[target] = files;
              queue.addAll(files.where(_isChapterFile));
            }
          }
        }
      }
    }

    final type = await storage.exists(ShelfRepository.typeFile) ? [ShelfRepository.typeFile] : <String>[];
    final extra = [for (final h in handbookFiles.values) ..._ordered(h)];
    return _Plan(
      name: name,
      files: [...type, ..._ordered(primary), ...extra],
      primary: primary,
      sizes: sizes,
      overrides: overrides,
      linkedHandbooks: linked,
      linkCount: linkCount,
      sample: sample,
    );
  }

  /// Folder by folder: `_book.md`, chapters, then media.
  static List<String> _ordered(List<String> files) {
    int rank(String f) {
      final parts = P.split(f);
      if (parts.length >= 3 && parts[1] == ShelfRepository.mediaDir) return 2;
      return parts.length == 2 && parts[1] == ShelfRepository.bookFile ? 0 : 1;
    }

    final byBook = <String, List<String>>{};
    for (final f in files) {
      byBook.putIfAbsent(P.split(f).first, () => []).add(f);
    }
    return [
      for (final l in byBook.values)
        ...(l..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.toLowerCase().compareTo(b.toLowerCase())))
    ];
  }

  static bool _isChapterFile(String f) {
    final parts = P.split(f);
    return parts.length == 2 && f.endsWith('.md') && parts[1] != ShelfRepository.bookFile;
  }
}

class _Plan {
  _Plan({
    required this.name,
    required this.files,
    required this.primary,
    required this.sizes,
    required this.overrides,
    required this.linkedHandbooks,
    required this.linkCount,
    required this.sample,
  });
  final String name;
  final List<String> files;
  final List<String> primary;
  final Map<String, int> sizes;
  final Map<String, String> overrides;
  final List<String> linkedHandbooks;
  final int linkCount;
  final ExportSample? sample;
}
