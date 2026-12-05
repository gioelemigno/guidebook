import 'dart:io';
import 'dart:typed_data';

import '../format/paths.dart';
import 'shelf_storage.dart';

/// A plain `dart:io` folder. Used for the app's private folders and in tests.
/// User-visible shelves on Android go through [SafStorage].
class IoStorage extends ShelfStorage {
  IoStorage(this.rootPath);
  final String rootPath;

  String _abs(String p) => p.isEmpty ? rootPath : '$rootPath/$p';

  @override
  Future<bool> exists(String path) async =>
      await File(_abs(path)).exists() || await Directory(_abs(path)).exists();

  @override
  Future<bool> isDir(String path) => Directory(_abs(path)).exists();

  @override
  Future<List<StorageEntry>> list(String dir) async {
    final d = Directory(_abs(dir));
    if (!await d.exists()) throw StorageUnavailable('No folder $dir');
    final out = <StorageEntry>[];
    await for (final e in d.list(followLinks: false)) {
      final st = await e.stat();
      out.add(StorageEntry(P.basename(e.path),
          isDir: e is Directory, size: st.size, modified: st.modified.millisecondsSinceEpoch));
    }
    return out;
  }

  @override
  Future<Uint8List> readBytes(String path) async {
    try {
      return await File(_abs(path)).readAsBytes();
    } on FileSystemException catch (e) {
      throw StorageUnavailable(e.message);
    }
  }

  /// Written to a temporary file, then renamed, so a crash never leaves a
  /// half-written chapter.
  @override
  Future<void> writeBytes(String path, Uint8List data) async {
    final f = File(_abs(path));
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.gbtmp');
    await tmp.writeAsBytes(data, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<void> createDir(String dir) => Directory(_abs(dir)).create(recursive: true);

  @override
  Future<void> delete(String path) async {
    final t = FileSystemEntity.typeSync(_abs(path), followLinks: false);
    if (t == FileSystemEntityType.directory) {
      await Directory(_abs(path)).delete(recursive: true);
    } else if (t != FileSystemEntityType.notFound) {
      await File(_abs(path)).delete();
    }
  }

  @override
  Future<void> move(String from, String to) async {
    await Directory(P.dirname(_abs(to))).create(recursive: true);
    if (await Directory(_abs(from)).exists()) {
      await Directory(_abs(from)).rename(_abs(to));
    } else {
      await File(_abs(from)).rename(_abs(to));
    }
  }
}
