import '../../app/services.dart';
import '../../data/data.dart';

/// A chapter with what the reader has done in it.
class ChapterData {
  ChapterData(this.chapter, this.follow, this.number, this.hasStartedAnything);
  final Chapter chapter;
  final ChapterFollow follow;

  /// Position of the chapter in its book (the "1" of "Chapter 1").
  final int number;
  final bool hasStartedAnything;
}

Future<ChapterData> loadChapterData(AppServices s, ShelfRepository repo, String book, String chapter) async {
  final c = await repo.loadChapter(book, chapter); // throws FormatProblem for a broken file
  // Marks of steps an outside edit removed are dropped (FORMAT.md section 9).
  await repo.reconcileProgress(book, chapter);
  final done = await s.progress.doneLabels(repo.shelfKey, book, chapter);
  final chosen = await s.progress.chosenWays(repo.shelfKey, book, chapter);
  final names = await repo.chapterNames(book);
  return ChapterData(c, ChapterFollow(c, done, chosen), names.indexOf(chapter) + 1, done.isNotEmpty);
}
