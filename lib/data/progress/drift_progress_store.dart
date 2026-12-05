import 'package:drift/drift.dart';

import 'progress_database.dart';
import 'progress_store.dart';

/// [ProgressStore] on SQLite through Drift.
class DriftProgressStore implements ProgressStore {
  DriftProgressStore(this._db);
  final ProgressDatabase _db;

  SimpleSelectStatement<$ProgressMarksTable, ProgressMark> _chapter(
          String shelf, String book, String chapter) =>
      _db.select(_db.progressMarks)
        ..where((t) => t.shelf.equals(shelf) & t.book.equals(book) & t.chapter.equals(chapter));

  @override
  Future<void> setDone(String shelf, String book, String chapter, String label, bool done) async {
    if (done) {
      await _db.into(_db.progressMarks).insertOnConflictUpdate(ProgressMarksCompanion.insert(
          shelf: shelf, book: book, chapter: chapter, label: label));
    } else {
      await (_db.delete(_db.progressMarks)
            ..where((t) =>
                t.shelf.equals(shelf) &
                t.book.equals(book) &
                t.chapter.equals(chapter) &
                t.label.equals(label)))
          .go();
    }
  }

  @override
  Future<bool> isDone(String shelf, String book, String chapter, String label) async =>
      (await doneLabels(shelf, book, chapter)).contains(label);

  @override
  Future<Set<String>> doneLabels(String shelf, String book, String chapter) async =>
      {for (final r in await _chapter(shelf, book, chapter).get()) r.label};

  @override
  Future<Map<int, String>> chosenWays(String shelf, String book, String chapter) async {
    final rows = await (_db.select(_db.wayChoices)
          ..where((t) => t.shelf.equals(shelf) & t.book.equals(book) & t.chapter.equals(chapter)))
        .get();
    return {for (final r in rows) r.step: r.letter};
  }

  @override
  Future<void> setChosenWay(String shelf, String book, String chapter, int number, String letter) =>
      _db.into(_db.wayChoices).insertOnConflictUpdate(WayChoicesCompanion.insert(
          shelf: shelf, book: book, chapter: chapter, step: number, letter: letter));

  Future<void> _putChoices(String shelf, String book, String chapter, Map<int, String> m) async {
    for (final e in m.entries) {
      await setChosenWay(shelf, book, chapter, e.key, e.value);
    }
  }

  @override
  Future<void> renameChapter(String shelf, String book, String from, String to) =>
      _db.transaction(() async {
        final rows = await _chapter(shelf, book, from).get();
        final choices = await chosenWays(shelf, book, from);
        await deleteChapter(shelf, book, from);
        for (final r in rows) {
          await setDone(shelf, book, to, r.label, true);
        }
        await _putChoices(shelf, book, to, choices);
      });

  @override
  Future<void> renameBook(String shelf, String from, String to) => _db.transaction(() async {
        final rows = await (_db.select(_db.progressMarks)
              ..where((t) => t.shelf.equals(shelf) & t.book.equals(from)))
            .get();
        final choices = await (_db.select(_db.wayChoices)
              ..where((t) => t.shelf.equals(shelf) & t.book.equals(from)))
            .get();
        await deleteBook(shelf, from);
        for (final r in rows) {
          await setDone(shelf, to, r.chapter, r.label, true);
        }
        for (final c in choices) {
          await setChosenWay(shelf, to, c.chapter, c.step, c.letter);
        }
      });

  @override
  Future<void> remapLabels(String shelf, String book, String chapter,
          Map<String, String> labelMap, Set<String> removed) =>
      _db.transaction(() async {
        final rows = await _chapter(shelf, book, chapter).get();
        final choices = remapChoices(await chosenWays(shelf, book, chapter), labelMap, removed);
        final next = <String>{};
        for (final r in rows) {
          if (labelMap.containsKey(r.label)) {
            next.add(labelMap[r.label]!);
          } else if (!removed.contains(r.label)) {
            next.add(r.label);
          }
        }
        await deleteChapter(shelf, book, chapter);
        for (final l in next) {
          await setDone(shelf, book, chapter, l, true);
        }
        await _putChoices(shelf, book, chapter, choices);
      });

  @override
  Future<void> retainOnly(String shelf, String book, String chapter, Set<String> valid) async {
    final rows = await _chapter(shelf, book, chapter).get();
    for (final r in rows) {
      if (!valid.contains(r.label)) await setDone(shelf, book, chapter, r.label, false);
    }
    for (final e in (await chosenWays(shelf, book, chapter)).entries) {
      if (!valid.contains('${e.key}${e.value}')) {
        await (_db.delete(_db.wayChoices)
              ..where((t) =>
                  t.shelf.equals(shelf) &
                  t.book.equals(book) &
                  t.chapter.equals(chapter) &
                  t.step.equals(e.key)))
            .go();
      }
    }
  }

  @override
  Future<void> deleteChapter(String shelf, String book, String chapter) async {
    await (_db.delete(_db.progressMarks)
          ..where((t) => t.shelf.equals(shelf) & t.book.equals(book) & t.chapter.equals(chapter)))
        .go();
    await (_db.delete(_db.wayChoices)
          ..where((t) => t.shelf.equals(shelf) & t.book.equals(book) & t.chapter.equals(chapter)))
        .go();
  }

  @override
  Future<void> deleteBook(String shelf, String book) async {
    await (_db.delete(_db.progressMarks)..where((t) => t.shelf.equals(shelf) & t.book.equals(book)))
        .go();
    await (_db.delete(_db.wayChoices)..where((t) => t.shelf.equals(shelf) & t.book.equals(book))).go();
  }

  @override
  Future<void> deleteShelf(String shelf) async {
    await (_db.delete(_db.progressMarks)..where((t) => t.shelf.equals(shelf))).go();
    await (_db.delete(_db.wayChoices)..where((t) => t.shelf.equals(shelf))).go();
  }
}
