import 'dart:convert';

import '../format/chapter_codec.dart';
import '../format/format_problem.dart';
import '../repository/shelf_repository.dart';

/// Read-only summary of a shelf built from its files (FORMAT.md section 12):
/// names and step lists, so lists open fast without parsing every file. It can
/// be deleted at any time and is rebuilt. Thumbnails and video lengths join it
/// in M4/M5.
class IndexedChapter {
  IndexedChapter(this.name, this.stepLabels);
  final String name;
  final List<String> stepLabels;

  Map<String, dynamic> toJson() => {'name': name, 'steps': stepLabels};
  static IndexedChapter fromJson(Map<String, dynamic> j) =>
      IndexedChapter(j['name'] as String, (j['steps'] as List).cast<String>());
}

class IndexedBook {
  IndexedBook(this.name, this.handbook, this.chapters);
  final String name;
  final bool handbook;
  final List<IndexedChapter> chapters;

  Map<String, dynamic> toJson() =>
      {'name': name, 'handbook': handbook, 'chapters': [for (final c in chapters) c.toJson()]};
  static IndexedBook fromJson(Map<String, dynamic> j) => IndexedBook(
      j['name'] as String,
      j['handbook'] as bool,
      [for (final c in j['chapters'] as List) IndexedChapter.fromJson(c as Map<String, dynamic>)]);
}

class ShelfIndex {
  ShelfIndex(this.fingerprint, this.typeName, this.books);

  /// Changes whenever a file of the shelf changes (name, size, date).
  final String fingerprint;
  final String typeName;
  final List<IndexedBook> books;

  String toJsonString() => jsonEncode({
        'v': 1,
        'fingerprint': fingerprint,
        'type': typeName,
        'books': [for (final b in books) b.toJson()],
      });

  static ShelfIndex? fromJsonString(String s) {
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      if (j['v'] != 1) return null;
      return ShelfIndex(j['fingerprint'] as String, j['type'] as String, [
        for (final b in j['books'] as List) IndexedBook.fromJson(b as Map<String, dynamic>)
      ]);
    } catch (_) {
      return null; // a damaged index is simply rebuilt
    }
  }
}

/// Where indexes are kept (app-private folder in production).
abstract class IndexCache {
  Future<String?> read(String shelfKey);
  Future<void> write(String shelfKey, String json);
  Future<void> clear();
}

class MemoryIndexCache implements IndexCache {
  final Map<String, String> _m = {};
  @override
  Future<String?> read(String shelfKey) async => _m[shelfKey];
  @override
  Future<void> write(String shelfKey, String json) async => _m[shelfKey] = json;
  @override
  Future<void> clear() async => _m.clear();
}

class ShelfIndexer {
  ShelfIndexer(this.cache);
  final IndexCache cache;

  /// Cached index when the files did not change, else a fresh one.
  Future<ShelfIndex> get(ShelfRepository repo) async {
    final fp = await fingerprint(repo);
    final cached = await cache.read(repo.shelfKey);
    if (cached != null) {
      final idx = ShelfIndex.fromJsonString(cached);
      if (idx != null && idx.fingerprint == fp) return idx;
    }
    final fresh = await build(repo, fp);
    await cache.write(repo.shelfKey, fresh.toJsonString());
    return fresh;
  }

  static Future<String> fingerprint(ShelfRepository repo) async {
    final s = repo.storage;
    final parts = <String>[];
    for (final e in await s.list('')) {
      if (!e.isDir || e.name.startsWith('.')) continue;
      for (final f in await s.list(e.name)) {
        if (!f.isDir && f.name.endsWith('.md')) {
          parts.add('${e.name}/${f.name}:${f.size}:${f.modified}');
        }
      }
    }
    parts.sort();
    return Object.hashAll(parts).toRadixString(16);
  }

  static Future<ShelfIndex> build(ShelfRepository repo, [String? fp]) async {
    final type = await repo.loadType();
    final books = <IndexedBook>[];
    for (final b in await repo.listBooks()) {
      final chapters = <IndexedChapter>[];
      List<String> names;
      try {
        names = await repo.chapterNames(b.name);
      } on FormatProblem {
        names = const []; // listed without chapters; opening it shows the error
      }
      for (final name in names) {
        final c = ChapterCodec.parse(await repo.storage.readText('${b.name}/$name.md'));
        chapters.add(IndexedChapter(name, [
          for (final s in c.steps) ...[s.label, for (final u in s.substeps) s.substepLabel(u)]
        ]));
      }
      books.add(IndexedBook(b.name, b.handbook, chapters));
    }
    return ShelfIndex(fp ?? await fingerprint(repo), type.name, books);
  }
}
