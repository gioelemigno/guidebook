import 'dart:convert';
import 'dart:typed_data';

import '../folders/library_service.dart';
import '../format/format_problem.dart';
import '../format/names.dart';
import '../format/type_codec.dart';
import '../model/shelf_type.dart';
import 'default_types.dart';
import 'type_store.dart';

/// The global shelf types: list, create, change, delete, and push a changed
/// type into the shelves that use it (FORMAT.md section 6).
///
/// A shelf is matched to a type by name: the `name:` in its
/// `.guidebook/type.yaml` is the name of the global type.
class TypeLibrary {
  TypeLibrary(this.store, this.library);
  final TypeStore store;
  final LibraryService library;

  /// Every type. The first time, the three starting types are written.
  Future<List<ShelfType>> list() async {
    if (!await store.seeded()) {
      for (final t in defaultShelfTypes) {
        await store.put(t);
      }
      await store.markSeeded();
    }
    return store.all();
  }

  Future<ShelfType?> find(String name) async {
    for (final t in await list()) {
      if (t.name == name) return t;
    }
    return null;
  }

  /// Null when [name] can be used for a new type, else what to tell the person.
  Future<String?> checkName(String name) async {
    final problem = Names.validate(name.trim(), existing: (await list()).map((t) => t.name));
    return problem?.message;
  }

  /// A new type. Throws [ArgumentError] with the message of [checkName] if the name is not usable.
  Future<void> create(ShelfType type) async {
    final problem = await checkName(type.name);
    if (problem != null) throw ArgumentError(problem);
    await store.put(type.copyWith(name: type.name.trim()));
  }

  /// Saves changes to an existing type (the name stays).
  Future<void> save(ShelfType type) => store.put(type);

  Future<void> delete(String name) => store.remove(name);

  /// Shelves that use this type, by the name in their copy.
  Future<List<ShelfSummary>> usedBy(String typeName) async =>
      [for (final s in await library.summaries()) if (s.status == ShelfStatus.ok && s.type?.name == typeName) s];

  /// Writes [type] as `.guidebook/type.yaml` into every shelf that uses it.
  /// Books keep their details. Returns how many shelves were updated.
  /// [renamedStepFields] (old -> new) are applied to the steps of every book.
  Future<int> updateShelves(ShelfType type, {Map<String, String> renamedStepFields = const {}}) async {
    var n = 0;
    for (final s in await usedBy(type.name)) {
      final repo = library.repositoryFor(s.ref);
      await repo.saveType(type);
      await repo.renameStepFields(renamedStepFields);
      n++;
    }
    return n;
  }

  // ---------------------------------------------------------- type files

  /// File name of an exported type: `Board programming.type.yaml`.
  static String fileName(ShelfType t) => '${t.name}.type.yaml';

  /// Content of the file written by "Export type": the same text as the
  /// `.guidebook/type.yaml` of a shelf (FORMAT.md section 6).
  static Uint8List fileBytes(ShelfType t) => Uint8List.fromList(utf8.encode(TypeCodec.write(t)));

  /// Adds the type of an exported file. The name decides:
  /// no such type: added; same name and content: nothing to add;
  /// same name, other content: added as `Name (2)`. Existing types never change.
  Future<TypeAdded> addFromFile(Uint8List bytes, {String file = 'type.yaml'}) async {
    final ShelfType t;
    try {
      t = TypeCodec.parse(utf8.decode(bytes), file: file);
    } on FormatException {
      throw FormatProblem(file: file, message: 'The file is not valid UTF-8 text');
    }
    return add(t);
  }

  Future<TypeAdded> add(ShelfType t) async {
    final all = await list();
    final same = all.where((x) => x.name == t.name);
    if (same.isEmpty) {
      await create(t);
      return TypeAdded(t, TypeOutcome.added);
    }
    if (same.first == t) return TypeAdded(same.first, TypeOutcome.existing);
    // Another type with other fields: an earlier "Name (2)" with this content is reused.
    for (final x in all) {
      if (x.name != t.name && x.copyWith(name: t.name) == t &&
          RegExp('^${RegExp.escape(t.name)} \\(\\d+\\)\$').hasMatch(x.name)) {
        return TypeAdded(x, TypeOutcome.existing);
      }
    }
    final name = Names.uniqueName(t.name, all.map((x) => x.name));
    final renamed = t.copyWith(name: name);
    await create(renamed);
    return TypeAdded(renamed, TypeOutcome.addedRenamed);
  }
}

enum TypeOutcome {
  /// The global list already had this type: the shelf points to it.
  existing,

  /// No type of that name: added.
  added,

  /// Same name with other fields: added as `Name (2)`.
  addedRenamed,
}

class TypeAdded {
  TypeAdded(this.type, this.outcome);

  /// The type in the global list that the file or shelf now points to.
  final ShelfType type;
  final TypeOutcome outcome;
}
