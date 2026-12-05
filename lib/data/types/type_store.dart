import 'dart:io';

import '../format/type_codec.dart';
import '../model/shelf_type.dart';

/// Where the global shelf types live (the templates of the "Shelf types"
/// screen). A shelf keeps its own copy in `.guidebook/type.yaml`; this is only
/// the list the app offers when creating a bookshelf.
abstract class TypeStore {
  /// Every type, in the order they were created.
  Future<List<ShelfType>> all();

  /// Adds the type, or replaces the one with the same name (same place in the list).
  Future<void> put(ShelfType type);

  Future<void> remove(String name);

  /// The first-run types were written once; a deleted one stays deleted.
  Future<bool> seeded();
  Future<void> markSeeded();
}

class MemoryTypeStore implements TypeStore {
  final List<ShelfType> _types = [];
  bool _seeded = false;

  @override
  Future<List<ShelfType>> all() async => List.of(_types);

  @override
  Future<void> put(ShelfType type) async {
    final i = _types.indexWhere((t) => t.name == type.name);
    i < 0 ? _types.add(type) : _types[i] = type;
  }

  @override
  Future<void> remove(String name) async => _types.removeWhere((t) => t.name == name);

  @override
  Future<bool> seeded() async => _seeded;

  @override
  Future<void> markSeeded() async => _seeded = true;
}

/// One `<name>.type.yaml` per type (the same text as the export file) in the
/// app's private folder, plus `_order.txt` (names, one per line).
class FileTypeStore implements TypeStore {
  FileTypeStore(this.dir);
  final Directory dir;

  File _file(String name) => File('${dir.path}/${name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_')}.type.yaml');
  File get _order => File('${dir.path}/_order.txt');
  File get _marker => File('${dir.path}/_seeded');

  Future<List<String>> _names() async =>
      await _order.exists() ? (await _order.readAsLines()).where((l) => l.trim().isNotEmpty).toList() : [];

  @override
  Future<List<ShelfType>> all() async {
    final out = <ShelfType>[];
    for (final n in await _names()) {
      final f = _file(n);
      if (!await f.exists()) continue;
      try {
        out.add(TypeCodec.parse(await f.readAsString(), file: f.path));
      } catch (_) {
        // a damaged template is skipped, never crashes the list
      }
    }
    return out;
  }

  @override
  Future<void> put(ShelfType type) async {
    await dir.create(recursive: true);
    await _file(type.name).writeAsString(TypeCodec.write(type));
    final names = await _names();
    if (!names.contains(type.name)) {
      names.add(type.name);
      await _order.writeAsString('${names.join('\n')}\n');
    }
  }

  @override
  Future<void> remove(String name) async {
    final f = _file(name);
    if (await f.exists()) await f.delete();
    final names = (await _names())..remove(name);
    await dir.create(recursive: true);
    await _order.writeAsString(names.isEmpty ? '' : '${names.join('\n')}\n');
  }

  @override
  Future<bool> seeded() => _marker.exists();

  @override
  Future<void> markSeeded() async {
    await dir.create(recursive: true);
    await _marker.writeAsString('1');
  }
}
