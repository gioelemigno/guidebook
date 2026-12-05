import 'dart:io';
import 'dart:typed_data';

/// The original photo and the strokes of a drawing (FORMAT.md section 8). They
/// live in the app's private storage, keyed by shelf, book and media path
/// (`media/img-0003.jpg`); they are never in the shelf folder and never
/// exported. The picture in the shelf is the drawn one.
abstract class DrawingStore {
  Future<Uint8List?> original(String shelf, String book, String media);

  /// The strokes as the drawing screen wrote them (JSON text), or null.
  Future<String?> strokes(String shelf, String book, String media);

  Future<void> save(String shelf, String book, String media,
      {required Uint8List original, required String strokes});

  /// Forgets one drawing ("Erase all" and deleting the picture).
  Future<void> delete(String shelf, String book, String media);

  Future<void> renameBook(String shelf, String from, String to);
  Future<void> deleteBook(String shelf, String book);
  Future<void> deleteShelf(String shelf);
}

/// In memory: tests.
class MemoryDrawingStore implements DrawingStore {
  final Map<(String, String, String), (Uint8List, String)> _items = {};

  int get count => _items.length;

  @override
  Future<Uint8List?> original(String shelf, String book, String media) async => _items[(shelf, book, media)]?.$1;

  @override
  Future<String?> strokes(String shelf, String book, String media) async => _items[(shelf, book, media)]?.$2;

  @override
  Future<void> save(String shelf, String book, String media, {required Uint8List original, required String strokes}) async =>
      _items[(shelf, book, media)] = (original, strokes);

  @override
  Future<void> delete(String shelf, String book, String media) async => _items.remove((shelf, book, media));

  @override
  Future<void> renameBook(String shelf, String from, String to) async {
    for (final k in _items.keys.where((k) => k.$1 == shelf && k.$2 == from).toList()) {
      _items[(shelf, to, k.$3)] = _items.remove(k)!;
    }
  }

  @override
  Future<void> deleteBook(String shelf, String book) async =>
      _items.removeWhere((k, _) => k.$1 == shelf && k.$2 == book);

  @override
  Future<void> deleteShelf(String shelf) async => _items.removeWhere((k, _) => k.$1 == shelf);
}

/// Files in a private folder of the app: `<root>/<shelf>/<book>/<name>.orig`
/// and `<name>.strokes.json`. Names are made safe, so any shelf id works.
class FileDrawingStore implements DrawingStore {
  FileDrawingStore(this.root);
  final Directory root;

  static String _safe(String s) => '${s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}-${_hash(s)}';

  /// FNV-1a, so the same name always gives the same folder (String.hashCode is not promised stable).
  static String _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }

  Directory _bookDir(String shelf, String book) => Directory('${root.path}/${_safe(shelf)}/${_safe(book)}');
  String _base(String shelf, String book, String media) =>
      '${_bookDir(shelf, book).path}/${_safe(media.split('/').last)}';

  @override
  Future<Uint8List?> original(String shelf, String book, String media) async {
    final f = File('${_base(shelf, book, media)}.orig');
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<String?> strokes(String shelf, String book, String media) async {
    final f = File('${_base(shelf, book, media)}.strokes.json');
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> save(String shelf, String book, String media, {required Uint8List original, required String strokes}) async {
    await _bookDir(shelf, book).create(recursive: true);
    final base = _base(shelf, book, media);
    final hadOriginal = await File('$base.orig').exists();
    // The first original is kept: later saves only change the strokes.
    if (!hadOriginal) await File('$base.orig').writeAsBytes(original, flush: true);
    await File('$base.strokes.json').writeAsString(strokes, flush: true);
  }

  @override
  Future<void> delete(String shelf, String book, String media) async {
    final base = _base(shelf, book, media);
    for (final e in ['.orig', '.strokes.json']) {
      final f = File('$base$e');
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Future<void> renameBook(String shelf, String from, String to) async {
    final d = _bookDir(shelf, from);
    if (await d.exists()) {
      final target = _bookDir(shelf, to);
      await target.parent.create(recursive: true);
      await d.rename(target.path);
    }
  }

  @override
  Future<void> deleteBook(String shelf, String book) async {
    final d = _bookDir(shelf, book);
    if (await d.exists()) await d.delete(recursive: true);
  }

  @override
  Future<void> deleteShelf(String shelf) async {
    final d = Directory('${root.path}/${_safe(shelf)}');
    if (await d.exists()) await d.delete(recursive: true);
  }
}
