import '../../app/services.dart';
import '../../data/data.dart';

class ChapterRow {
  ChapterRow(this.name, this.steps, this.done);
  final String name;

  /// Steps counted as in the design: ways 2a and 2b are one step.
  final int steps;
  final int done;

  String get progressLine {
    final s = '$steps ${steps == 1 ? 'step' : 'steps'}';
    if (steps == 0) return 'no steps yet';
    return done == 0 ? '$s · not started' : '$s · $done done';
  }
}

class BookData {
  BookData(this.meta, this.chapters, this.missingStandard);
  final BookMeta meta;
  final List<ChapterRow> chapters;

  /// Standard chapters of the shelf type this book does not have yet.
  final List<StandardChapter> missingStandard;
}

final _number = RegExp(r'^(\d+)');

Future<BookData> loadBookData(AppServices s, ShelfRepository repo, String book, ShelfType type) async {
  final meta = await repo.loadBookMeta(book); // throws FormatProblem for a broken _book.md
  final index = await s.indexer.get(repo);
  final ib = index.books.where((b) => b.name == book).firstOrNull;
  final rows = <ChapterRow>[];
  for (final name in await repo.chapterNames(book)) {
    final labels = ib?.chapters.where((c) => c.name == name).firstOrNull?.stepLabels ?? const [];
    final numbers = {for (final l in labels) if (!l.contains('.')) _number.firstMatch(l)!.group(1)!};
    final done = await s.progress.doneLabels(repo.shelfKey, book, name);
    final doneNumbers = {for (final l in done) if (!l.contains('.') && _number.hasMatch(l)) _number.firstMatch(l)!.group(1)!};
    rows.add(ChapterRow(name, numbers.length, doneNumbers.intersection(numbers).length));
  }
  final have = rows.map((r) => r.name.toLowerCase()).toSet();
  return BookData(meta, rows, [for (final c in type.chapters) if (!have.contains(c.name.toLowerCase())) c]);
}
