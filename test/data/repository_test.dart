import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/format/chapter_codec.dart';
import 'package:guidebook/data/format/chapter_ops.dart';
import 'package:guidebook/data/format/format_problem.dart';
import 'package:guidebook/data/format/links.dart';
import 'package:guidebook/data/index/shelf_index.dart';
import 'package:guidebook/data/model/model.dart';
import 'package:guidebook/data/progress/progress_store.dart';
import 'package:guidebook/data/repository/shelf_repository.dart';
import 'package:guidebook/data/storage/io_storage.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

import 'fixtures.dart';

void main() {
  group('step field rename', () {
    test('rows follow a renamed field in every book; other files are not touched', () async {
      final shelf = electronicsShelf();
      final r = repoFor(shelf);
      final c = await r.loadChapter('ESP32', 'Setup');
      await r.saveChapter('ESP32', 'Setup', c.copyWith(steps: [
        c.steps.first.copyWith(fields: {'Torque': '1.2', 'Part': 'A'}),
        ...c.steps.skip(1)
      ]));
      final other = await shelf.readText('ESP32/First program.md');
      expect(await r.renameStepFields({'Torque': 'Tightening torque'}), 1);
      expect((await r.loadChapter('ESP32', 'Setup')).steps.first.fields, {'Tightening torque': '1.2', 'Part': 'A'});
      expect(await shelf.readText('ESP32/First program.md'), other);
      expect(await r.renameStepFields({'Torque': 'X'}), 0);
    });

    test('a name already used in the step keeps both values; a swap works', () {
      final c = Chapter(steps: [
        Step(number: 1, title: 'A', fields: const {'A': '1', 'B': '2'}),
        Step(number: 2, title: 'B', fields: const {'A': '1', 'C': '3'}),
      ]);
      final r = ChapterOps.renameStepFields(c, {'A': 'C'});
      expect(r.steps[0].fields, {'C': '1', 'B': '2'});
      expect(r.steps[1].fields, {'A': '1', 'C': '3'});
      final swap = ChapterOps.renameStepFields(c, {'A': 'B', 'B': 'A'});
      expect(swap.steps[0].fields, {'B': '1', 'A': '2'});
    });
  });

  group('reading shelves', () {
    test('ESP32 shelf: type, books, handbook, chapter order, details', () async {
      final r = repoFor(electronicsShelf());
      expect((await r.loadType()).name, 'Board programming');
      final books = await r.listBooks();
      expect(books.map((b) => (b.name, b.handbook)), [('ESP32', false), ('Install Arduino IDE', true)]);
      expect(await r.chapterNames('ESP32'), ['Setup', 'First program', 'Wi-Fi connection']);
      expect((await r.loadBookMeta('ESP32')).details['Clock'], '240 MHz');
      final c = await r.loadChapter('ESP32', 'Setup');
      expect(c.steps.length, 4);
    });

    test('watch ETA 2824-2', () async {
      final r = repoFor(watchShelf());
      final m = await r.loadBookMeta('ETA 2824-2');
      expect(m.details, {'Jewels': '25', 'Beat rate': '28800 bph'});
      final t = await r.loadType();
      expect(t.fields.first.type, FieldType.number);
      final c = await r.loadChapter('ETA 2824-2', 'Disassembly');
      expect(c.steps[0].substeps.single.title, 'Pull the stem');
    });

    test('chapters not listed come last, listed names without a file are skipped', () async {
      final s = electronicsShelf();
      await s.writeText('ESP32/Zeta.md', '## 1 Z\n');
      await s.writeText('ESP32/Alpha.md', '## 1 A\n');
      await s.writeText('ESP32/_book.md', '---\nchapters:\n  - Wi-Fi connection\n  - Ghost\n  - Setup\n---\n');
      expect(await repoFor(s).chapterNames('ESP32'),
          ['Wi-Fi connection', 'Setup', 'Alpha', 'First program', 'Zeta']);
    });

    test('a folder with .md files and no _book.md is a book with no details', () async {
      final s = MemoryStorage.withFiles({'Notes/One.md': '## 1 A\n'});
      final r = repoFor(s);
      expect((await r.listBooks()).single.name, 'Notes');
      expect((await r.loadBookMeta('Notes')).details, isEmpty);
      expect((await r.loadType()).name, 'No details');
    });
  });

  group('broken files', () {
    test('a broken _book.md throws with file and line and is not changed', () async {
      final s = electronicsShelf();
      const broken = '---\nchapters: [oops\n---\n';
      await s.writeText('ESP32/_book.md', broken);
      final r = repoFor(s);
      await expectLater(r.loadBookMeta('ESP32'),
          throwsA(isA<FormatProblem>().having((e) => e.file, 'file', 'ESP32/_book.md')));
      await expectLater(r.createChapter('ESP32', 'New'), throwsA(isA<FormatProblem>()));
      expect(await s.readText('ESP32/_book.md'), broken);
      // the shelf still lists the book; opening it shows the error window
      expect((await r.listBooks()).map((b) => b.name), contains('ESP32'));
    });

    test('a broken type.yaml throws', () async {
      final s = electronicsShelf();
      await s.writeText('.guidebook/type.yaml', 'name: [');
      await expectLater(repoFor(s).loadType(), throwsA(isA<FormatProblem>()));
      expect(await s.readText('.guidebook/type.yaml'), 'name: [');
    });

    test('a file that is not UTF-8 text', () async {
      final s = electronicsShelf();
      await s.writeBytes('ESP32/Setup.md', Uint8List.fromList([0xff, 0xfe, 0x41]));
      await expectLater(repoFor(s).loadChapter('ESP32', 'Setup'), throwsA(isA<FormatProblem>()));
    });
  });

  group('names and renames follow links and progress', () {
    test('rename the handbook rewrites links in every book', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'Install Arduino IDE', 'Windows', '1', true);
      await r.renameBook('Install Arduino IDE', 'Arduino IDE (2)');
      expect(await s.exists('Install Arduino IDE'), false);
      expect(await s.exists('Arduino IDE (2)/Windows.md'), true);
      expect(await s.readText('ESP32/Setup.md'), contains('[Install Arduino IDE](../Arduino%20IDE%20%282%29/_book.md)'));
      expect(await p.isDone('shelf', 'Arduino IDE (2)', 'Windows', '1'), true);
      // Reading it back still resolves
      final refs = await r.references('ESP32', 'Setup', '1');
      expect(refs.single.kind, LinkKind.handbook);
      expect(refs.single.missing, false);
    });

    test('rename a chapter: file, chapters list, links, progress', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '2a.1', true);
      await r.renameChapter('ESP32', 'Setup', 'Getting started');
      expect(await s.exists('ESP32/Setup.md'), false);
      expect((await r.chapterNames('ESP32')).first, 'Getting started');
      expect(await s.readText('ESP32/_book.md'), contains('- Getting started'));
      expect(await s.readText('ESP32/First program.md'),
          contains('(Getting%20started.md#3%20Select%20the%20board%20and%20port)'));
      expect(await p.isDone('shelf', 'ESP32', 'Getting started', '2a.1'), true);
    });

    test('name rules are enforced', () async {
      final r = repoFor(electronicsShelf());
      await expectLater(r.createBook('esp32'), throwsA(isA<NameException>()));
      await expectLater(r.renameChapter('ESP32', 'Setup', 'a/b'), throwsA(isA<NameException>()));
      await expectLater(r.createChapter('ESP32', 'First PROGRAM'), throwsA(isA<NameException>()));
    });

    test('retitle and renumber rewrite #anchor links and move progress', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '3', true);
      await p.setDone('shelf', 'ESP32', 'Setup', '3.1', true);
      await p.setDone('shelf', 'ESP32', 'Setup', '1', true);
      final before = await r.loadChapter('ESP32', 'Setup');
      final after = ChapterOps.addStep(before, afterGroup: 0, title: 'Inserted'); // 3 becomes 4
      await r.saveChapter('ESP32', 'Setup', after, before: before);
      expect(await s.readText('ESP32/First program.md'), contains('Setup.md#4%20Select%20the%20board%20and%20port'));
      expect(await p.doneLabels('shelf', 'ESP32', 'Setup'), {'1', '4', '4.1'});
      // the saved file parses to the new structure
      expect((await r.loadChapter('ESP32', 'Setup')).steps.map((x) => x.label), ['1', '2', '3a', '3b', '4']);
    });

    test('deleting a step drops its marks and only its media', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '2a', true);
      final before = await r.loadChapter('ESP32', 'Setup');
      final after = ChapterOps.removeGroup(before, 1); // 2a and 2b
      await r.saveChapter('ESP32', 'Setup', after, before: before);
      expect(await s.exists('ESP32/media/img-0002.jpg'), false);
      expect(await s.exists('ESP32/media/vid-0001.mp4'), false);
      expect(await s.exists('ESP32/media/img-0003.jpg'), false);
      expect(await s.exists('ESP32/media/img-0001.jpg'), true);
      expect(await p.doneLabels('shelf', 'ESP32', 'Setup'), isEmpty);
    });

    test('media used by another chapter is kept', () async {
      final s = electronicsShelf();
      await s.writeText('ESP32/Wi-Fi connection.md', '## 1 Connect\n![](media/img-0002.jpg)\n');
      final r = repoFor(s);
      final before = await r.loadChapter('ESP32', 'Setup');
      await r.saveChapter('ESP32', 'Setup', ChapterOps.removeGroup(before, 1), before: before);
      expect(await s.exists('ESP32/media/img-0002.jpg'), true);
    });

    test('deleting a chapter and a book clears marks', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '1', true);
      await r.deleteChapter('ESP32', 'Setup');
      expect(await s.exists('ESP32/Setup.md'), false);
      expect(await s.readText('ESP32/_book.md'), isNot(contains('- Setup')));
      expect(p.count, 0);
      await r.deleteBook('ESP32');
      expect(await s.exists('ESP32'), false);
    });
  });

  group('references and Linked from', () {
    test('missing links are flagged, not removed', () async {
      final s = electronicsShelf();
      await s.writeText('ESP32/Setup.md',
          '## 1 A\nSee [gone](../Nope/_book.md) and [step](First%20program.md#9%20Missing) and [ok](First%20program.md#1%20Blink).\n');
      final refs = await repoFor(s).references('ESP32', 'Setup', '1');
      expect(refs.map((e) => (e.kind, e.missing)),
          [(LinkKind.handbook, true), (LinkKind.step, true), (LinkKind.step, false)]);
      expect(await s.readText('ESP32/Setup.md'), contains('[gone](../Nope/_book.md)'));
    });

    test('Linked from lists the steps that cite a handbook', () async {
      final l = await repoFor(electronicsShelf()).linkedFrom('Install Arduino IDE');
      expect(l.single.book, 'ESP32');
      expect(l.single.chapter, 'Setup');
      expect(l.single.stepLabel, '1');
    });
  });

  group('creating and media', () {
    test('create book, handbook, chapter, media counters', () async {
      final s = MemoryStorage();
      final r = repoFor(s);
      await r.saveType(const ShelfType(name: 'T'));
      await r.createBook('ESP32', details: {'MCU': 'ESP32'});
      await r.createBook('IDE', handbook: true);
      await r.createChapter('ESP32', 'Setup');
      expect(await s.readText('ESP32/_book.md'), contains('chapters:\n  - Setup'));
      expect((await r.loadBookMeta('IDE')).handbook, true);
      final a = await r.addMedia('ESP32', Uint8List.fromList([1]), video: false);
      final b = await r.addMedia('ESP32', Uint8List.fromList([1]), video: false);
      final v = await r.addMedia('ESP32', Uint8List.fromList([1]), video: true);
      expect([a, b, v], ['media/img-0001.jpg', 'media/img-0002.jpg', 'media/vid-0001.mp4']);
    });

    test('details edited in the app keep unknown front matter written by Obsidian', () async {
      final s = electronicsShelf();
      await s.writeText('ESP32/_book.md', '${esp32Book.replaceFirst('---\n', '---\ntags: [esp, board]\n')}Own notes\n');
      final r = repoFor(s);
      final m = await r.loadBookMeta('ESP32');
      await r.saveBookMeta('ESP32', m.copyWith(details: {...m.details, 'MCU': 'ESP32-S3'}));
      final t = await s.readText('ESP32/_book.md');
      expect(t, contains('tags: [esp, board]'));
      expect(t, contains('MCU: ESP32-S3'));
      expect(t, contains('---\nOwn notes\n\n## Chapters\n\n1. [Setup](Setup.md)'));
    });
  });

  group('outside edits', () {
    test('reconcile drops marks of steps removed in Obsidian', () async {
      final s = electronicsShelf();
      final p = MemoryProgressStore();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '3', true);
      await p.setDone('shelf', 'ESP32', 'Setup', '7', true);
      await r.reconcileProgress('ESP32', 'Setup');
      expect(await p.doneLabels('shelf', 'ESP32', 'Setup'), {'3'});
    });
  });

  group('index', () {
    test('built from files, cached while unchanged, rebuilt after a change', () async {
      final s = electronicsShelf();
      final r = repoFor(s);
      final idx = ShelfIndexer(MemoryIndexCache());
      final a = await idx.get(r);
      expect(a.books.firstWhere((b) => b.name == 'ESP32').chapters.first.stepLabels.take(3), ['1', '2a', '2a.1']);
      expect(identical(await idx.get(r), a), false); // reloaded from cache JSON
      expect((await idx.get(r)).fingerprint, a.fingerprint);
      await s.writeText('ESP32/Setup.md', '## 1 Only\n');
      final b = await idx.get(r);
      expect(b.fingerprint, isNot(a.fingerprint));
      expect(b.books.firstWhere((x) => x.name == 'ESP32').chapters.first.stepLabels, ['1']);
    });
  });

  group('real folder (IoStorage), as Obsidian would leave it', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('gb'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('write, rename and read back on disk', () async {
      final r = repoFor(MemoryStorage()); // placeholder to reuse helpers
      expect(r, isNotNull);
      final io = IoStorage(dir.path);
      final repo = ShelfRepository(io, progress: MemoryProgressStore(), shelfKey: dir.path);
      await repo.saveType(const ShelfType(name: 'T'));
      await repo.createBook('ESP32');
      await repo.createChapter('ESP32', 'Setup', chapter: ChapterCodec.parse(esp32Setup));
      await repo.renameChapter('ESP32', 'Setup', 'Start');
      expect(File('${dir.path}/ESP32/Start.md').existsSync(), true);
      expect(File('${dir.path}/ESP32/Setup.md').existsSync(), false);
      expect(File('${dir.path}/ESP32/Start.md').readAsStringSync(), esp32Setup);
      expect(Directory(dir.path).listSync().whereType<File>(), isEmpty);
      // no temp files left behind
      expect(Directory('${dir.path}/ESP32').listSync().any((e) => e.path.endsWith('.gbtmp')), false);
    });
  });
}
