import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../format/paths.dart';
import '../storage/shelf_storage.dart';

/// The files of an export or an import: shelf-relative path -> content.
typedef FileMap = Map<String, Uint8List>;

/// Zip and folder reading/writing of a [FileMap] (FORMAT.md section 10).
class FilePackage {
  FilePackage._();

  /// Zip with every file at its path (no extra top folder).
  static Uint8List zip(FileMap files) {
    final a = Archive();
    for (final e in files.entries) {
      a.add(ArchiveFile.bytes(e.key, e.value));
    }
    return ZipEncoder().encodeBytes(a);
  }

  /// Reads a zip. Folders, `__MACOSX`, `.DS_Store` and unsafe paths (`..`,
  /// absolute) are skipped.
  static FileMap unzip(Uint8List bytes) {
    final out = <String, Uint8List>{};
    for (final f in ZipDecoder().decodeBytes(bytes)) {
      if (!f.isFile) continue;
      final path = P.normalize(f.name.replaceAll('\\', '/'));
      if (path == null || path.isEmpty || f.name.startsWith('/')) continue;
      if (path.startsWith('__MACOSX/') || P.basename(path) == '.DS_Store') continue;
      out[path] = f.readBytes() ?? Uint8List(0);
    }
    return out;
  }

  /// Writes the files under [dir] of [storage].
  static Future<void> writeTo(ShelfStorage storage, String dir, FileMap files) async {
    for (final e in files.entries) {
      await storage.writeBytes(P.join(dir, e.key), e.value);
    }
  }
}
