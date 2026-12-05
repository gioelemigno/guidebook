import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A shelf the app knows about. The folder is the shelf.
class ShelfRef {
  const ShelfRef({required this.id, required this.uri, required this.name, this.inRoot = true});

  /// Stable key (progress and index are stored under it). Never changes, even
  /// if the folder is chosen again.
  final String id;

  /// Current folder handle (Android URI). Changes with "Choose the folder again".
  final String uri;
  final String name;

  /// Found inside the bookshelves folder (true) or opened in place from
  /// elsewhere with "Open a bookshelf folder" (false). Never copied.
  final bool inRoot;

  ShelfRef copyWith({String? uri, String? name}) =>
      ShelfRef(id: id, uri: uri ?? this.uri, name: name ?? this.name, inRoot: inRoot);

  Map<String, dynamic> toJson() => {'id': id, 'uri': uri, 'name': name, 'inRoot': inRoot};
  static ShelfRef fromJson(Map<String, dynamic> j) => ShelfRef(
      id: j['id'] as String,
      uri: j['uri'] as String,
      name: j['name'] as String,
      inRoot: j['inRoot'] as bool? ?? true);
}

/// The shelves list, remembered between runs: which folder holds the shelves
/// (the "Bookshelves folder" of Settings) and every shelf seen. A shelf that
/// disappears from disk stays here so the Library can show "Folder not found"
/// instead of silently forgetting it.
class ShelfRegistry {
  ShelfRegistry(this._prefs);
  final SharedPreferences _prefs;

  static const _kRoot = 'registry.root';
  static const _kShelves = 'registry.shelves';
  static const _kBuiltIn = 'registry.builtinDone';

  /// True once the built-in shelf was offered on this install (FORMAT.md section 11:
  /// copied on first run only, never overwritten by updates).
  bool get builtInDone => _prefs.getBool(_kBuiltIn) ?? false;
  Future<void> markBuiltInDone() => _prefs.setBool(_kBuiltIn, true);

  ({String uri, String name})? get root {
    final s = _prefs.getString(_kRoot);
    if (s == null) return null;
    final j = jsonDecode(s) as Map<String, dynamic>;
    return (uri: j['uri'] as String, name: j['name'] as String);
  }

  Future<void> setRoot(String uri, String name) =>
      _prefs.setString(_kRoot, jsonEncode({'uri': uri, 'name': name}));

  List<ShelfRef> get shelves {
    final s = _prefs.getString(_kShelves);
    if (s == null) return [];
    try {
      return [
        for (final e in jsonDecode(s) as List) ShelfRef.fromJson(e as Map<String, dynamic>)
      ];
    } catch (_) {
      return []; // a damaged list is rebuilt by the next scan
    }
  }

  Future<void> _save(List<ShelfRef> l) =>
      _prefs.setString(_kShelves, jsonEncode([for (final r in l) r.toJson()]));

  /// Adds or updates (same id) a shelf.
  Future<void> upsert(ShelfRef ref) async {
    final l = shelves;
    final i = l.indexWhere((r) => r.id == ref.id);
    i >= 0 ? l[i] = ref : l.add(ref);
    await _save(l);
  }

  Future<void> remove(String id) async =>
      _save(shelves.where((r) => r.id != id).toList());

  /// "Choose the folder again": same id, new folder handle (and name).
  Future<void> relink(String id, String uri, String name) async {
    final l = shelves;
    final i = l.indexWhere((r) => r.id == id);
    if (i >= 0) l[i] = l[i].copyWith(uri: uri, name: name);
    await _save(l);
  }
}
