import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/book_codec.dart';
import 'package:guidebook/data/format/chapters_block.dart';

import 'fixtures.dart';

void main() {
  group('ChaptersBlock', () {
    test('is added after the introduction, numbered, with encoded links', () {
      final out = ChaptersBlock.apply('Intro text.\n', ['Setup', 'First program']);
      expect(out, 'Intro text.\n\n## Chapters\n\n1. [Setup](Setup.md)\n2. [First program](First%20program.md)\n');
    });

    test('is replaced in place, keeping text above and below', () {
      const body = 'Intro.\n\n## Chapters\n\n1. [A](A.md)\n2. [B](B.md)\n\n## Notes\nMy notes.\n';
      final out = ChaptersBlock.apply(body, ['B', 'A', 'C']);
      expect(out, 'Intro.\n\n## Chapters\n\n1. [B](B.md)\n2. [A](A.md)\n3. [C](C.md)\n\n## Notes\nMy notes.\n');
    });

    test('goes away when there are no chapters, and nothing is added to an empty book', () {
      expect(ChaptersBlock.apply('Intro.\n\n## Chapters\n\n1. [A](A.md)\n', []), 'Intro.\n');
      expect(ChaptersBlock.apply('', []), '');
      expect(ChaptersBlock.apply('', ['A']), '## Chapters\n\n1. [A](A.md)\n');
    });

    test('strip gives back the text without the block', () {
      expect(ChaptersBlock.strip('Intro.\n\n## Chapters\n\n1. [A](A.md)\n\n## Notes\nx'), 'Intro.\n\n\n## Notes\nx');
      expect(ChaptersBlock.strip('Just text'), 'Just text');
    });
  });

  group('_book.md', () {
    test('the introduction does not contain the list; the list follows chapters:', () {
      final text = BookCodec.write(const BookMeta(chapters: ['Setup', 'First program']), existing: '---\nhandbook: false\n---\nMy intro.\n', file: '_book.md');
      expect(text, contains('My intro.\n\n## Chapters\n\n1. [Setup](Setup.md)\n2. [First program](First%20program.md)\n'));
      final back = BookCodec.parse(text, file: '_book.md');
      expect(back.intro, 'My intro.');
      expect(back.chapters, ['Setup', 'First program']);
      // writing again changes nothing
      expect(BookCodec.write(back, existing: text, file: '_book.md'), text);
    });

    test('reorder, rename, add and delete keep the list in the order of chapters:', () async {
      final shelf = electronicsShelf();
      final repo = repoFor(shelf);
      Future<String> book() => shelf.readText('ESP32/_book.md');
      final start = (await repo.loadBookMeta('ESP32')).chapters;
      await repo.reorderChapters('ESP32', [start[1], start[2], start[0]]);
      var t = await book();
      final order = (await repo.loadBookMeta('ESP32')).chapters;
      expect(order, [start[1], start[2], start[0]]);
      expect(t, contains('## Chapters\n\n1. [${order[0]}]'));
      expect(RegExp(r'^\d+\. \[(.*?)\]', multiLine: true).allMatches(t).map((m) => m.group(1)), order);
      await repo.renameChapter('ESP32', order[0], 'Renamed');
      t = await book();
      expect(t, contains('[Renamed](Renamed.md)'));
      await repo.deleteChapter('ESP32', 'Renamed');
      t = await book();
      expect(t, isNot(contains('Renamed')));
      expect(RegExp(r'^\d+\. \[(.*?)\]', multiLine: true).allMatches(t).map((m) => m.group(1)), (await repo.loadBookMeta('ESP32')).chapters);
    });
  });
}
