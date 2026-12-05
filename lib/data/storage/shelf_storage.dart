import 'dart:convert';
import 'dart:typed_data';

/// One entry of a folder listing.
class StorageEntry {
  const StorageEntry(this.name, {required this.isDir, this.size = 0, this.modified = 0});
  final String name;
  final bool isDir;
  final int size;

  /// Milliseconds since epoch (0 when unknown).
  final int modified;
}

/// Raised when the folder cannot be reached any more (permission revoked,
/// folder moved). The shelf shows "Folder not found" (FORMAT.md section 12);
/// nothing is deleted.
class StorageUnavailable implements Exception {
  StorageUnavailable(this.message);
  final String message;
  @override
  String toString() => 'StorageUnavailable: $message';
}

/// File access under one root folder (a shelf, or the folder that holds
/// shelves). Paths are relative to the root, use `/`, never start with `/`,
/// and `''` is the root itself.
///
/// Implementations: [MemoryStorage] (tests), [IoStorage] (dart:io folder),
/// [SafStorage] (Android folder grant). Everything above this interface is
/// storage agnostic.
abstract class ShelfStorage {
  Future<bool> exists(String path);
  Future<bool> isDir(String path);

  /// Children of a folder (not recursive). Throws if [dir] does not exist.
  Future<List<StorageEntry>> list(String dir);

  Future<Uint8List> readBytes(String path);
  Future<void> writeBytes(String path, Uint8List data);

  /// Creates the folder and its parents; no error if it exists.
  Future<void> createDir(String dir);

  /// Deletes a file or a folder with everything in it; no error if missing.
  Future<void> delete(String path);

  /// Renames or moves a file or folder inside the root.
  Future<void> move(String from, String to);

  // ---- helpers built on the primitives

  Future<String> readText(String path) async =>
      utf8.decode(await readBytes(path), allowMalformed: false);

  /// UTF-8, `\n` line endings (FORMAT.md section 13).
  Future<void> writeText(String path, String text) =>
      writeBytes(path, Uint8List.fromList(utf8.encode(text)));

  /// All files under [dir], shelf-relative, depth first.
  Future<List<String>> listFilesRecursive(String dir) async {
    final out = <String>[];
    Future<void> walk(String d) async {
      for (final e in await list(d)) {
        final p = d.isEmpty ? e.name : '$d/${e.name}';
        if (e.isDir) {
          await walk(p);
        } else {
          out.add(p);
        }
      }
    }

    if (await exists(dir)) await walk(dir);
    return out;
  }

  /// Copies a file or folder inside the root (read + write).
  Future<void> copy(String from, String to) async {
    if (await isDir(from)) {
      await createDir(to);
      for (final e in await list(from)) {
        await copy('$from/${e.name}', '$to/${e.name}');
      }
    } else {
      await writeBytes(to, await readBytes(from));
    }
  }
}
