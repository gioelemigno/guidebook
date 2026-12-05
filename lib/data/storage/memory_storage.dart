import 'dart:convert';
import 'dart:typed_data';

import '../format/paths.dart';
import 'shelf_storage.dart';

/// In-memory storage for unit tests.
class MemoryStorage extends ShelfStorage {
  final Map<String, Uint8List> _files = {};
  final Set<String> _dirs = {''};
  int _clock = 1;

  /// Test helper: write many text files at once.
  static MemoryStorage withFiles(Map<String, String> files) {
    final s = MemoryStorage();
    files.forEach((p, t) {
      s._ensureParents(p);
      s._files[p] = Uint8List.fromList(utf8.encode(t));
    });
    return s;
  }

  void _ensureParents(String path) {
    var d = P.dirname(path);
    while (d.isNotEmpty) {
      _dirs.add(d);
      d = P.dirname(d);
    }
  }

  /// All file paths (sorted), for assertions.
  List<String> get paths => _files.keys.toList()..sort();

  @override
  Future<bool> exists(String path) async => _files.containsKey(path) || _dirs.contains(path);

  @override
  Future<bool> isDir(String path) async => _dirs.contains(path);

  @override
  Future<List<StorageEntry>> list(String dir) async {
    if (!_dirs.contains(dir)) throw StorageUnavailable('No folder $dir');
    final out = <String, StorageEntry>{};
    for (final f in _files.entries) {
      if (P.dirname(f.key) == dir) {
        out[P.basename(f.key)] = StorageEntry(P.basename(f.key), isDir: false, size: f.value.length, modified: _clock);
      }
    }
    for (final d in _dirs) {
      if (d.isNotEmpty && P.dirname(d) == dir) {
        out[P.basename(d)] = StorageEntry(P.basename(d), isDir: true);
      }
    }
    return out.values.toList();
  }

  @override
  Future<Uint8List> readBytes(String path) async {
    final f = _files[path];
    if (f == null) throw StorageUnavailable('No file $path');
    return f;
  }

  @override
  Future<void> writeBytes(String path, Uint8List data) async {
    _ensureParents(path);
    _files[path] = data;
    _clock++;
  }

  @override
  Future<void> createDir(String dir) async {
    _dirs.add(dir);
    _ensureParents(dir);
  }

  @override
  Future<void> delete(String path) async {
    _files.remove(path);
    _files.removeWhere((k, _) => P.isUnder(k, path));
    _dirs.removeWhere((d) => d.isNotEmpty && P.isUnder(d, path));
  }

  @override
  Future<void> move(String from, String to) async {
    _ensureParents(to);
    final f = _files.remove(from);
    if (f != null) {
      _files[to] = f;
      return;
    }
    for (final k in _files.keys.toList()) {
      final n = P.moveUnder(k, from, to);
      if (n != null) _files[n] = _files.remove(k)!;
    }
    for (final d in _dirs.toList()) {
      final n = P.moveUnder(d, from, to);
      if (n != null) {
        _dirs.remove(d);
        _dirs.add(n);
      }
    }
  }
}
