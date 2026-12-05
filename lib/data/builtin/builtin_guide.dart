import '../folders/library_service.dart';
import '../folders/shelf_registry.dart';
import '../storage/shelf_storage.dart';
import '../transfer/file_map.dart';

/// Where the shipped files come from (FORMAT.md section 11). In the app they
/// are Flutter assets; tests give them from memory. Keys are paths inside the
/// shelf folder: `.guidebook/type.yaml`, `Guidebook/_book.md`, ...
abstract interface class GuideSource {
  Future<FileMap> load();
}

/// The built-in bookshelf "Application software" with its handbook "Guidebook".
///
/// It is shipped as ordinary files in the storage format. [installFirstRun]
/// copies it once; after that it is a normal shelf, and app updates never touch
/// it. [restoreFiles] gives the handbook again for "Restore the Guidebook guide".
class BuiltInGuide {
  BuiltInGuide({required this.source, required this.library, required this.registry, required this.storageFor});

  static const shelfName = 'Application software';
  static const handbookName = 'Guidebook';

  final GuideSource source;
  final LibraryService library;
  final ShelfRegistry registry;
  final ShelfStorage Function(String uri) storageFor;

  /// The shelf in the bookshelves folder, if the app knows it.
  ShelfRef? get existing {
    for (final r in registry.shelves) {
      if (r.inRoot && r.name == shelfName) return r;
    }
    return null;
  }

  /// On the first run with a bookshelves folder: copies the shelf, once.
  /// Returns the new shelf, or null when nothing was done.
  Future<ShelfRef?> installFirstRun() async {
    if (registry.builtInDone || library.root == null) return null;
    final ref = await install();
    await registry.markBuiltInDone();
    return ref;
  }

  /// Copies the shelf into the bookshelves folder. Null when a folder with this
  /// name is already there (it is never overwritten) or there is no folder.
  Future<ShelfRef?> install() async {
    final root = library.root;
    if (root == null) return null;
    await library.scan();
    if (existing != null) return null;
    final taken = await library.access.subfolders(root.uri);
    if (taken.any((f) => f.name.toLowerCase() == shelfName.toLowerCase())) return null;
    final files = await source.load();
    if (files.isEmpty) return null; // nothing shipped
    final folder = await library.access.createFolder(root.uri, shelfName);
    await FilePackage.writeTo(storageFor(folder.uri), '', files);
    final ref = ShelfRef(id: folder.uri, uri: folder.uri, name: folder.name);
    await registry.upsert(ref);
    return ref;
  }

  /// The handbook alone, laid out like an exported package, for the import
  /// flow (so a clash with the handbook you have asks Keep both / Replace).
  Future<FileMap> restoreFiles() async {
    final all = await source.load();
    return {for (final e in all.entries) if (e.key.startsWith('$handbookName/')) e.key: e.value};
  }
}
