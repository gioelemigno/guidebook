import 'dart:typed_data';

import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

import '../format/paths.dart';
import 'shelf_storage.dart';

/// Android folder access (Storage Access Framework). [treeUri] is the folder
/// granted once through the system picker (persistable permission), for
/// example `Documents/Guidebook/` or any shelf opened with "Open a bookshelf
/// folder". Paths are resolved from the tree URI one segment at a time.
///
/// Not unit-tested (needs a device); the logic above it is tested with
/// [MemoryStorage] and [IoStorage] through the same interface.
class SafStorage extends ShelfStorage {
  SafStorage(this.treeUri, {SafUtil? util, SafStream? stream})
      : _util = util ?? SafUtil(),
        _stream = stream ?? SafStream();

  final String treeUri;
  final SafUtil _util;
  final SafStream _stream;

  /// Folder listings kept for a few seconds. Android resolves a path one
  /// segment at a time, which is slow; one listing per folder answers every
  /// lookup inside it. Any write clears the cache, and so does age, so edits
  /// made by another app (Obsidian) show up after [_ttl].
  static const _ttl = Duration(seconds: 8);
  final Map<String, ({DateTime at, List<SafDocumentFile> items})> _listings = {};
  SafDocumentFile? _root;

  void _forget() => _listings.clear();

  Future<List<SafDocumentFile>> _children(String dir, SafDocumentFile d) async {
    final hit = _listings[dir];
    if (hit != null && DateTime.now().difference(hit.at) < _ttl) return hit.items;
    final items = await _util.list(d.uri);
    _listings[dir] = (at: DateTime.now(), items: items);
    return items;
  }

  Future<SafDocumentFile?> _stat(String path) async {
    if (path.isEmpty) {
      return _root ??= await _util.documentFileFromUri(treeUri, true);
    }
    final parent = P.dirname(path);
    final pd = await _stat(parent);
    if (pd == null || !pd.isDir) return null;
    final name = P.basename(path);
    for (final c in await _children(parent, pd)) {
      if (c.name == name) return c;
    }
    return null;
  }

  @override
  Future<bool> exists(String path) async => (await _guard(() => _stat(path))) != null;

  @override
  Future<bool> isDir(String path) async => (await _guard(() => _stat(path)))?.isDir ?? false;

  @override
  Future<List<StorageEntry>> list(String dir) async {
    final d = await _guard(() => _stat(dir));
    if (d == null || !d.isDir) throw StorageUnavailable('No folder $dir');
    final l = await _guard(() => _children(dir, d));
    return [
      for (final e in l)
        StorageEntry(e.name, isDir: e.isDir, size: e.length, modified: e.lastModified)
    ];
  }

  @override
  Future<Uint8List> readBytes(String path) async {
    final f = await _guard(() => _stat(path));
    if (f == null || f.isDir) throw StorageUnavailable('No file $path');
    return _guard(() => _stream.readFileBytes(f.uri));
  }

  @override
  Future<void> writeBytes(String path, Uint8List data) async {
    _forget();
    final parent = P.dirname(path);
    if (parent.isNotEmpty) await createDir(parent);
    final parentUri = parent.isEmpty ? treeUri : (await _stat(parent))!.uri;
    await _guard(() => _stream.writeFileBytes(
          parentUri,
          P.basename(path),
          _mime(path),
          data,
          overwrite: true,
        ));
    _forget();
  }

  @override
  Future<void> createDir(String dir) async {
    _forget();
    if (dir.isEmpty) return;
    await _guard(() => _util.mkdirp(treeUri, P.split(dir)));
    _forget();
  }

  @override
  Future<void> delete(String path) async {
    _forget();
    final f = await _guard(() => _stat(path));
    if (f == null) return;
    await _guard(() => _util.delete(f.uri, f.isDir));
    _forget();
  }

  @override
  Future<void> move(String from, String to) async {
    _forget();
    final f = await _guard(() => _stat(from));
    if (f == null) throw StorageUnavailable('No file $from');
    if (P.dirname(from) == P.dirname(to)) {
      await _guard(() => _util.rename(f.uri, f.isDir, P.basename(to)));
      _forget();
      return;
    }
    final fromParent = (await _stat(P.dirname(from)))!;
    await createDir(P.dirname(to));
    final toParent = (await _stat(P.dirname(to)))!;
    final moved = await _guard(() => _util.moveTo(f.uri, f.isDir, fromParent.uri, toParent.uri));
    if (moved.name != P.basename(to)) {
      await _guard(() => _util.rename(moved.uri, f.isDir, P.basename(to)));
    }
    _forget();
  }

  static String _mime(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.md')) return 'text/markdown';
    if (p.endsWith('.yaml') || p.endsWith('.yml')) return 'application/x-yaml';
    if (p.endsWith('.jpg') || p.endsWith('.jpeg')) return 'image/jpeg';
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.mp4')) return 'video/mp4';
    return 'application/octet-stream';
  }

  /// Any platform failure means we lost access: report "Folder not found".
  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on StorageUnavailable {
      rethrow;
    } catch (e) {
      throw StorageUnavailable('$e');
    }
  }
}
