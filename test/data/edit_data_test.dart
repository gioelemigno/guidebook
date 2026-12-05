import 'dart:io';
import 'dart:typed_data';


import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/chapter_codec.dart';
import 'package:guidebook/app/media_picker.dart';
import 'package:guidebook/features/edit/drawing/strokes.dart';

import 'fixtures.dart';

void main() {
  group('ChapterOps.keepWay', () {
    test('keeps one way, drops the others and the letter, renumbers the rest', () {
      final c = ChapterCodec.parse(esp32Setup);
      final keep = c.steps.firstWhere((s) => s.label == '2b');
      final out = ChapterOps.keepWay(c, keep.id);
      expect(out.steps.map((s) => s.label), ['1', '2', '3']);
      expect(out.steps[1].title, 'Install the package by hand');
      expect(out.steps[1].substeps.single.title, 'Download the package');
      final edit = ChapterOps.diff(c, out);
      expect(edit.labelMap.containsKey('3'), isFalse); // step 3 keeps its number
      expect(edit.headingMap['2b Install the package by hand'], '2 Install the package by hand');
    });
  });

  group('repository: media and links for the editors', () {
    test('replaceMedia keeps the name; discardMedia removes only unused files', () async {
      final shelf = electronicsShelf();
      final repo = repoFor(shelf);
      await repo.replaceMedia('ESP32', 'media/img-0002.jpg', Uint8List.fromList([9, 9]));
      expect(await shelf.readBytes('ESP32/media/img-0002.jpg'), [9, 9]);
      final added = await repo.addMedia('ESP32', Uint8List.fromList([1]), video: false);
      expect(added, 'media/img-0004.jpg');
      await repo.discardMedia('ESP32', added);
      expect(await shelf.exists('ESP32/$added'), isFalse);
      await repo.discardMedia('ESP32', 'media/img-0002.jpg'); // used by Setup: stays
      expect(await shelf.exists('ESP32/media/img-0002.jpg'), isTrue);
    });

    test('media size', () async {
      final repo = repoFor(electronicsShelf());
      expect(await repo.mediaSize('ESP32', const MediaRef('media/img-0001.jpg')), 1);
      expect(await repo.mediaSize('ESP32', const MediaRef('media/none.jpg')), isNull);
    });

    test('link targets: handbooks first, with their chapters', () async {
      final repo = repoFor(electronicsShelf());
      final t = await repo.linkTargets();
      expect(t.map((x) => x.book), ['Install Arduino IDE', 'ESP32']);
      expect(t.first.handbook, isTrue);
      expect(t.first.chapters, ['Windows', 'macOS', 'Linux']);
    });

    test('links are written relative to the book of the chapter', () {
      final repo = repoFor(electronicsShelf());
      expect(repo.linkTo(fromBook: 'ESP32', book: 'Install Arduino IDE', text: 'Install Arduino IDE'), '[Install Arduino IDE](../Install%20Arduino%20IDE/_book.md)');
      expect(repo.linkTo(fromBook: 'ESP32', book: 'Install Arduino IDE', chapter: 'macOS', text: 'macOS'), '[macOS](../Install%20Arduino%20IDE/macOS.md)');
      expect(repo.linkTo(fromBook: 'ESP32', book: 'ESP32', chapter: 'First program', text: 'x'), '[x](First%20program.md)');
    });

    test('deleting a book forgets its drawings', () async {
      final shelf = electronicsShelf();
      final drawings = MemoryDrawingStore();
      final repo = ShelfRepository(shelf, progress: MemoryProgressStore(), shelfKey: 'shelf', drawings: drawings);
      await drawings.save('shelf', 'ESP32', 'media/img-0002.jpg', original: Uint8List(1), strokes: '{}');
      await repo.deleteBook('ESP32');
      expect(drawings.count, 0);
    });
  });

  group('drawings', () {
    test('file store keeps the first original and the latest strokes, and follows a rename', () async {
      final dir = await Directory.systemTemp.createTemp('drawings');
      addTearDown(() => dir.delete(recursive: true));
      final store = FileDrawingStore(dir);
      await store.save('shelf', 'ESP32', 'media/img-0001.jpg', original: Uint8List.fromList([1]), strokes: 'a');
      await store.save('shelf', 'ESP32', 'media/img-0001.jpg', original: Uint8List.fromList([2]), strokes: 'b');
      expect(await store.original('shelf', 'ESP32', 'media/img-0001.jpg'), [1]);
      expect(await store.strokes('shelf', 'ESP32', 'media/img-0001.jpg'), 'b');
      await store.renameBook('shelf', 'ESP32', 'ESP32 v2');
      expect(await store.original('shelf', 'ESP32 v2', 'media/img-0001.jpg'), [1]);
      expect(await store.original('shelf', 'ESP32', 'media/img-0001.jpg'), isNull);
      await store.delete('shelf', 'ESP32 v2', 'media/img-0001.jpg');
      expect(await store.strokes('shelf', 'ESP32 v2', 'media/img-0001.jpg'), isNull);
    });

    test('strokes survive JSON; broken JSON gives an empty drawing', () {
      final s = [
        Stroke(tool: DrawTool.pen, color: 0xFFFFD25E, size: 0.01, points: const [Offset(0.1, 0.2), Offset(0.3, 0.4)]),
        Stroke(tool: DrawTool.text, color: 0xFFF1EFE8, size: 0.01, points: const [Offset(0.5, 0.5)], text: 'Paste the URL here'),
      ];
      final back = strokesFromJson(strokesToJson(s));
      expect(back.length, 2);
      expect(back[0].points, s[0].points);
      expect(back[1].text, 'Paste the URL here');
      expect(strokesFromJson('not json'), isEmpty);
      expect(strokesFromJson(null), isEmpty);
    });

    test('the eraser hits a line near it and not far away', () {
      final line = Stroke(tool: DrawTool.arrow, color: 0, size: 0.01, points: const [Offset(0.1, 0.1), Offset(0.9, 0.1)]);
      expect(strokeNear(line, const Offset(0.5, 0.11), 0.03, 1.5), isTrue);
      expect(strokeNear(line, const Offset(0.5, 0.5), 0.03, 1.5), isFalse);
    });
  });

  test('a large video is longer than 2 minutes or bigger than 100 MB', () {
    PickedMedia v(Duration d, int bytes) => PickedMedia(name: 'v.mp4', bytes: Uint8List(bytes), isVideo: true, duration: d);
    expect(isLargeVideo(v(const Duration(minutes: 2), 10)), isFalse);
    expect(isLargeVideo(v(const Duration(minutes: 2, seconds: 1), 10)), isTrue);
    expect(isLargeVideo(PickedMedia(name: 'p.jpg', bytes: Uint8List(10), isVideo: false)), isFalse);
  });
}
