import '../folders/folder_access.dart';
import '../folders/library_service.dart';
import '../folders/shelf_registry.dart';
import '../repository/shelf_repository.dart';
import '../types/type_library.dart';
import '../model/model.dart';

/// What the app found in a folder picked with "Open a bookshelf folder".
class FolderInspection {
  FolderInspection(this.folder, this.type);
  final PickedFolder folder;

  /// The folder's `.guidebook/type.yaml`; null when it has none (for example
  /// an Obsidian folder: the person chooses a type).
  final ShelfType? type;
}

/// The result shown in the "Imported: bookshelf" dialog.
class OpenedShelf {
  OpenedShelf({required this.ref, required this.books, required this.handbooks, this.typeAdded});
  final ShelfRef ref;
  final int books, handbooks;

  /// Set when the folder's type was added to Shelf types (new or renamed).
  final TypeAdded? typeAdded;
}

/// "Open a bookshelf folder" (FORMAT.md section 10): the folder is used where
/// it is, never copied.
class ShelfOpener {
  ShelfOpener(this.library, this.types);
  final LibraryService library;
  final TypeLibrary types;

  Future<FolderInspection> inspect(PickedFolder f) async {
    final repo = library.repositoryFor(ShelfRef(id: f.uri, uri: f.uri, name: f.name, inRoot: false));
    final has = await repo.storage.exists(ShelfRepository.typeFile);
    return FolderInspection(f, has ? await repo.loadType() : null);
  }

  /// Opens the folder. With a `type.yaml` it decides the type (see
  /// [TypeLibrary.add]); the shelf's copy is renamed to `Name (2)` only when
  /// the type was added under that name. Without one, [chosen] is the type the
  /// person picked (null = "No details", nothing is written).
  Future<OpenedShelf> open(FolderInspection i, {ShelfType? chosen}) async {
    final ref = await library.openInPlace(i.folder);
    final repo = library.repositoryFor(ref);
    TypeAdded? added;
    if (i.type != null) {
      added = await types.add(i.type!);
      if (added.type.name != i.type!.name) await repo.saveType(added.type);
    } else if (chosen != null) {
      await repo.saveType(chosen);
    }
    final books = await repo.listBooks();
    return OpenedShelf(
      ref: ref,
      books: books.where((b) => !b.handbook).length,
      handbooks: books.where((b) => b.handbook).length,
      typeAdded: added != null && added.outcome != TypeOutcome.existing ? added : null,
    );
  }
}
