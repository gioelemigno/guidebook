/// Where the reader is, per step (FORMAT.md section 9). Progress lives only on
/// the phone: never in the shelf folder, never exported.
///
/// Key: shelf, book, chapter, label ("2", "2a", "2a.1"). [shelf] is an opaque
/// id chosen by the app (the shelf folder's URI or path).
abstract class ProgressStore {
  Future<void> setDone(String shelf, String book, String chapter, String label, bool done);
  Future<bool> isDone(String shelf, String book, String chapter, String label);

  /// Labels done in one chapter.
  Future<Set<String>> doneLabels(String shelf, String book, String chapter);

  /// The way the reader chose for each step that has ways: step number ->
  /// letter ("2" -> "a"). Kept next to the marks, on the phone only.
  Future<Map<int, String>> chosenWays(String shelf, String book, String chapter);
  Future<void> setChosenWay(String shelf, String book, String chapter, int number, String letter);

  /// Chapter renamed: marks follow.
  Future<void> renameChapter(String shelf, String book, String from, String to);

  /// Book renamed: marks follow.
  Future<void> renameBook(String shelf, String from, String to);

  /// Steps renumbered: [labelMap] old -> new moves marks. Marks whose label is
  /// in [removed] (and not remapped) are dropped. A mark whose label no longer
  /// exists after an outside edit is dropped by [retainOnly].
  Future<void> remapLabels(String shelf, String book, String chapter,
      Map<String, String> labelMap, Set<String> removed);

  /// Keeps only the marks of this chapter whose label is in [valid].
  Future<void> retainOnly(String shelf, String book, String chapter, Set<String> valid);

  Future<void> deleteChapter(String shelf, String book, String chapter);
  Future<void> deleteBook(String shelf, String book);
  Future<void> deleteShelf(String shelf);
}

final _wayLabel = RegExp(r'^(\d+)([a-z])$');

/// New choices after a renumbering: a choice follows its way's label; one
/// whose way was removed is dropped. Shared by every implementation.
Map<int, String> remapChoices(Map<int, String> old, Map<String, String> labelMap, Set<String> removed) {
  final out = <int, String>{};
  for (final e in old.entries) {
    final label = '${e.key}${e.value}';
    final mapped = labelMap[label] ?? (removed.contains(label) ? null : label);
    final m = mapped == null ? null : _wayLabel.firstMatch(mapped);
    if (m != null) out[int.parse(m.group(1)!)] = m.group(2)!;
  }
  return out;
}

/// In-memory implementation: unit tests, and a fallback if the database cannot
/// be opened.
class MemoryProgressStore implements ProgressStore {
  final Set<(String, String, String, String)> _marks = {};
  final Map<(String, String, String), Map<int, String>> _choices = {};

  int get count => _marks.length;

  @override
  Future<void> setDone(String shelf, String book, String chapter, String label, bool done) async {
    final k = (shelf, book, chapter, label);
    done ? _marks.add(k) : _marks.remove(k);
  }

  @override
  Future<bool> isDone(String shelf, String book, String chapter, String label) async =>
      _marks.contains((shelf, book, chapter, label));

  @override
  Future<Set<String>> doneLabels(String shelf, String book, String chapter) async => {
        for (final m in _marks)
          if (m.$1 == shelf && m.$2 == book && m.$3 == chapter) m.$4
      };

  @override
  Future<Map<int, String>> chosenWays(String shelf, String book, String chapter) async =>
      Map.of(_choices[(shelf, book, chapter)] ?? const {});

  @override
  Future<void> setChosenWay(String shelf, String book, String chapter, int number, String letter) async =>
      (_choices[(shelf, book, chapter)] ??= {})[number] = letter;

  @override
  Future<void> renameChapter(String shelf, String book, String from, String to) async {
    final c = _choices.remove((shelf, book, from));
    if (c != null) _choices[(shelf, book, to)] = c;
    final moved = _marks.where((m) => m.$1 == shelf && m.$2 == book && m.$3 == from).toList();
    _marks.removeAll(moved);
    _marks.addAll(moved.map((m) => (m.$1, m.$2, to, m.$4)));
  }

  @override
  Future<void> renameBook(String shelf, String from, String to) async {
    for (final k in _choices.keys.where((k) => k.$1 == shelf && k.$2 == from).toList()) {
      _choices[(shelf, to, k.$3)] = _choices.remove(k)!;
    }
    final moved = _marks.where((m) => m.$1 == shelf && m.$2 == from).toList();
    _marks.removeAll(moved);
    _marks.addAll(moved.map((m) => (m.$1, to, m.$3, m.$4)));
  }

  @override
  Future<void> remapLabels(String shelf, String book, String chapter,
      Map<String, String> labelMap, Set<String> removed) async {
    final k = (shelf, book, chapter);
    if (_choices.containsKey(k)) _choices[k] = remapChoices(_choices[k]!, labelMap, removed);
    final mine = _marks.where((m) => m.$1 == shelf && m.$2 == book && m.$3 == chapter).toList();
    _marks.removeAll(mine);
    for (final m in mine) {
      if (labelMap.containsKey(m.$4)) {
        _marks.add((m.$1, m.$2, m.$3, labelMap[m.$4]!));
      } else if (!removed.contains(m.$4)) {
        _marks.add(m);
      }
    }
  }

  @override
  Future<void> retainOnly(String shelf, String book, String chapter, Set<String> valid) async {
    _choices[(shelf, book, chapter)]?.removeWhere((n, l) => !valid.contains('$n$l'));
    _marks.removeWhere(
        (m) => m.$1 == shelf && m.$2 == book && m.$3 == chapter && !valid.contains(m.$4));
  }

  @override
  Future<void> deleteChapter(String shelf, String book, String chapter) async {
    _choices.remove((shelf, book, chapter));
    _marks.removeWhere((m) => m.$1 == shelf && m.$2 == book && m.$3 == chapter);
  }

  @override
  Future<void> deleteBook(String shelf, String book) async {
    _choices.removeWhere((k, _) => k.$1 == shelf && k.$2 == book);
    _marks.removeWhere((m) => m.$1 == shelf && m.$2 == book);
  }

  @override
  Future<void> deleteShelf(String shelf) async {
    _choices.removeWhere((k, _) => k.$1 == shelf);
    _marks.removeWhere((m) => m.$1 == shelf);
  }
}
