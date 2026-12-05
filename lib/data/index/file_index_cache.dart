import 'dart:io';

import 'shelf_index.dart';

/// Index cache as JSON files in an app-private folder. Deleting the folder is
/// always safe: indexes are rebuilt from the shelf files.
class FileIndexCache implements IndexCache {
  FileIndexCache(this.dir);
  final Directory dir;

  File _file(String key) => File('${dir.path}/${Object.hash(key, 0).toRadixString(16)}.json');

  @override
  Future<String?> read(String shelfKey) async {
    final f = _file(shelfKey);
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String shelfKey, String json) async {
    await dir.create(recursive: true);
    await _file(shelfKey).writeAsString(json);
  }

  @override
  Future<void> clear() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
