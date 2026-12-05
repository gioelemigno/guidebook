import '../format/format_problem.dart';
import '../format/names.dart';
import '../model/model.dart';
import '../repository/shelf_repository.dart';
import '../storage/shelf_storage.dart';
import 'folder_access.dart';
import 'shelf_registry.dart';

enum ShelfStatus {
  ok,

  /// The folder cannot be reached any more: "Folder not found". Nothing is deleted.
  missing,

  /// The shelf is reachable but its `type.yaml` cannot be read.
  broken,
}

/// One card of the Library.
class ShelfSummary {
  ShelfSummary({
    required this.ref,
    required this.status,
    this.type,
    this.books = const [],
    this.problem,
  });
  final ShelfRef ref;
  final ShelfStatus status;
  final ShelfType? type;

  /// Books and handbooks, in shelf order (used to draw the spines).
  final List<BookSummary> books;
  final FormatProblem? problem;

  int get bookCount => books.where((b) => !b.handbook).length;
  int get handbookCount => books.where((b) => b.handbook).length;
}

/// Finds the shelves for the Library: subfolders of the bookshelves folder
/// plus shelves opened in place, merged with what the registry remembers.
class LibraryService {
  LibraryService({
    required this.access,
    required this.registry,
    required this.storageFor,
    required this.repositoryFor,
  });

  final FolderAccess access;
  final ShelfRegistry registry;
  final ShelfStorage Function(String uri) storageFor;
  final ShelfRepository Function(ShelfRef ref) repositoryFor;

  ({String uri, String name})? get root => registry.root;

  /// Sets the bookshelves folder (granted by the user once) and scans it.
  Future<void> setRoot(PickedFolder f) async {
    await registry.setRoot(f.uri, f.name);
    await scan();
  }

  /// Adds every subfolder of the root to the registry. Folders already known
  /// (same uri, or same name in the root) keep their id.
  Future<void> scan() async {
    final r = registry.root;
    if (r == null) return;
    List<PickedFolder> subs;
    try {
      subs = await access.subfolders(r.uri);
    } catch (_) {
      return; // root unreachable: shelves stay listed, shown as not found
    }
    final known = registry.shelves;
    for (final f in subs) {
      if (f.name.startsWith('.')) continue;
      final i = known.indexWhere((k) => k.uri == f.uri || (k.inRoot && k.name == f.name));
      if (i >= 0) {
        if (known[i].uri != f.uri) await registry.relink(known[i].id, f.uri, f.name);
      } else {
        await registry.upsert(ShelfRef(id: f.uri, uri: f.uri, name: f.name));
      }
    }
  }

  /// "Open a bookshelf folder": opened in place, never copied.
  Future<ShelfRef> openInPlace(PickedFolder f) async {
    final existing = registry.shelves.where((k) => k.uri == f.uri);
    if (existing.isNotEmpty) return existing.first;
    final ref = ShelfRef(id: f.uri, uri: f.uri, name: f.name, inRoot: false);
    await registry.upsert(ref);
    return ref;
  }

  /// Name problem (text for the field) of a new shelf, or null when it can be used.
  /// The shelf becomes a folder inside the bookshelves folder.
  Future<String?> checkShelfName(String name) async {
    final taken = {for (final r in registry.shelves.where((r) => r.inRoot)) r.name};
    try {
      taken.addAll([for (final f in await access.subfolders(registry.root!.uri)) f.name]);
    } catch (_) {}
    return Names.validate(name.trim(), existing: taken)?.message;
  }

  /// New empty bookshelf: a folder in the bookshelves folder holding a copy of
  /// [type] in `.guidebook/type.yaml` (FORMAT.md section 6).
  Future<ShelfRef> createShelf(String name, ShelfType type) async {
    final root = registry.root;
    if (root == null) throw StateError('The bookshelves folder is not chosen yet');
    final problem = await checkShelfName(name);
    if (problem != null) throw ArgumentError(problem);
    final f = await access.createFolder(root.uri, name.trim());
    final ref = ShelfRef(id: f.uri, uri: f.uri, name: f.name);
    await registry.upsert(ref);
    await repositoryFor(ref).saveType(type);
    return ref;
  }

  /// Deletes the shelf folder with everything in it and forgets the shelf. A
  /// folder that is already gone is not an error. Progress and drawings are
  /// removed by the caller ([AppServices.deleteShelf]).
  Future<void> deleteShelf(ShelfRef ref) async {
    if (await access.isReachable(ref.uri)) await access.deleteFolder(ref.uri);
    await registry.remove(ref.id);
  }

  /// "Choose the folder again" for a missing shelf.
  Future<void> relink(ShelfRef ref, PickedFolder f) =>
      registry.relink(ref.id, f.uri, f.name);

  /// Summaries of every known shelf, sorted by name.
  Future<List<ShelfSummary>> summaries() async {
    await scan();
    final out = <ShelfSummary>[];
    for (final ref in registry.shelves) {
      out.add(await summarize(ref));
    }
    out.sort((a, b) => a.ref.name.toLowerCase().compareTo(b.ref.name.toLowerCase()));
    return out;
  }

  Future<ShelfSummary> summarize(ShelfRef ref) async {
    if (!await access.isReachable(ref.uri)) {
      return ShelfSummary(ref: ref, status: ShelfStatus.missing);
    }
    final repo = repositoryFor(ref);
    try {
      final type = await repo.loadType();
      final books = await repo.listBooks();
      return ShelfSummary(ref: ref, status: ShelfStatus.ok, type: type, books: books);
    } on FormatProblem catch (e) {
      return ShelfSummary(ref: ref, status: ShelfStatus.broken, problem: e);
    } on StorageUnavailable {
      return ShelfSummary(ref: ref, status: ShelfStatus.missing);
    }
  }
}
