import '../../data/data.dart';

/// A book or handbook with what its card on the shelf shows.
class BookEntry {
  BookEntry(this.summary, this.meta, this.chapters, this.linkedCount);
  final BookSummary summary;
  final BookMeta meta;
  final List<String> chapters;

  /// Handbooks only: how many steps link to it ("linked 4×").
  final int linkedCount;
}

class ShelfData {
  ShelfData(this.ref, this.type, this.books);
  final ShelfRef ref;
  final ShelfType type;
  final List<BookEntry> books;

  List<BookEntry> get plainBooks => books.where((b) => !b.summary.handbook).toList();
  List<BookEntry> get handbooks => books.where((b) => b.summary.handbook).toList();

  /// "Xtensa LX6 · 240 MHz · 3.3 V": first three details in the order of the
  /// shelf type's fields.
  String detailsLine(BookEntry b) {
    final vals = [
      for (final f in type.fields)
        if ((b.meta.details[f.name] ?? '').isNotEmpty) b.meta.details[f.name]!
    ];
    return vals.take(3).join(' · ');
  }
}

Future<ShelfData> loadShelfData(ShelfRepository repo, ShelfRef ref) async {
  final type = await repo.loadType();
  final out = <BookEntry>[];
  for (final b in await repo.listBooks()) {
    BookMeta meta;
    try {
      meta = await repo.loadBookMeta(b.name);
    } on FormatProblem {
      meta = const BookMeta(); // the book shows its error when opened
    }
    var chapters = <String>[];
    var linked = 0;
    try {
      chapters = await repo.chapterNames(b.name);
      linked = b.handbook ? (await repo.linkedFrom(b.name)).length : 0;
    } on FormatProblem {
      // The card still shows; opening the book shows the error window.
    }
    out.add(BookEntry(b, meta, chapters, linked));
  }
  return ShelfData(ref, type, out);
}
