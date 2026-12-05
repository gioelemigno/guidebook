import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/book_codec.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

import 'fixtures.dart';

ShelfRepository emptyShelf([ProgressStore? p]) =>
    repoFor(MemoryStorage.withFiles({'.guidebook/type.yaml': boardType}), p);

Exporter exporterOf(MemoryStorage s) => Exporter(repoFor(s), shelfName: 'Electronic boards');

Future<FileMap> exportBook(MemoryStorage s, {bool handbooks = true}) =>
    exporterOf(s).build(ExportRequest(ExportScope.book, book: 'ESP32', includeHandbooks: handbooks));

void main() {
  group('export', () {
    test('a book with its linked handbooks: the files of FORMAT.md section 10', () async {
      final s = electronicsShelf();
      final p = await exporterOf(s).preview(const ExportRequest(ExportScope.book, book: 'ESP32'));
      expect(p.name, 'ESP32');
      expect(p.chapters, 3);
      expect(p.photos, 3);
      expect(p.videos, 1);
      expect(p.linkedHandbooks, ['Install Arduino IDE']);
      expect(p.missingLinks, 0);
      expect(p.files.first, '.guidebook/type.yaml');
      expect(p.files, containsAll(['ESP32/_book.md', 'ESP32/Setup.md', 'ESP32/media/img-0001.jpg', 'Install Arduino IDE/_book.md', 'Install Arduino IDE/Windows.md']));
      expect(p.files.indexOf('ESP32/_book.md'), lessThan(p.files.indexOf('ESP32/Setup.md')));
      expect(p.files.indexOf('ESP32/Setup.md'), lessThan(p.files.indexOf('ESP32/media/img-0001.jpg')));
      expect(p.sample!.file, 'Setup.md');
      expect(p.sample!.raw, '../Install%20Arduino%20IDE/_book.md');
    });

    test('without the handbooks the links stay and are counted', () async {
      final s = electronicsShelf();
      final p = await exporterOf(s).preview(const ExportRequest(ExportScope.book, book: 'ESP32', includeHandbooks: false));
      expect(p.files.any((f) => f.startsWith('Install Arduino IDE/')), isFalse);
      expect(p.missingLinks, greaterThan(0));
      final files = await exportBook(s, handbooks: false);
      expect(utf8.decode(files['ESP32/Setup.md']!), contains('(../Install%20Arduino%20IDE/_book.md)'));
    });

    test('a chapter: only that chapter, a _book.md listing only it, only its media', () async {
      final s = electronicsShelf();
      final e = exporterOf(s);
      final files = await e.build(const ExportRequest(ExportScope.chapter, book: 'ESP32', chapter: 'Setup', includeHandbooks: false));
      expect(files.keys.where((f) => f.startsWith('ESP32/')).toSet(), contains('ESP32/Setup.md'));
      expect(files.containsKey('ESP32/First program.md'), isFalse);
      final meta = BookCodec.parse(utf8.decode(files['ESP32/_book.md']!), file: '_book.md');
      expect(meta.chapters, ['Setup']);
      expect(meta.details['Clock'], '240 MHz');
      final used = (await repoFor(s).loadChapter('ESP32', 'Setup')).mediaPaths.toSet();
      final media = files.keys.where((f) => f.contains('/media/')).map((f) => f.substring('ESP32/'.length)).toSet();
      expect(media, used);
      // the stored book is untouched
      expect((await repoFor(s).loadBookMeta('ESP32')).chapters.length, 3);
    });

    test('a shelf: every book and handbook, no progress, nothing outside the folders', () async {
      final s = electronicsShelf();
      final files = await exporterOf(s).build(const ExportRequest(ExportScope.shelf));
      expect(files.keys, containsAll(['.guidebook/type.yaml', 'ESP32/_book.md', 'Install Arduino IDE/Linux.md']));
      expect((await exporterOf(s).preview(const ExportRequest(ExportScope.shelf))).name, 'Electronic boards');
    });

    test('zip round trip', () async {
      final files = await exportBook(electronicsShelf());
      final back = FilePackage.unzip(FilePackage.zip(files));
      expect(back.keys.toSet(), files.keys.toSet());
      expect(back['ESP32/Setup.md'], files['ESP32/Setup.md']);
    });

    test('unsafe zip paths are skipped', () {
      final z = FilePackage.zip({'ok/_book.md': Uint8List(1), '../evil.md': Uint8List(1), '__MACOSX/x': Uint8List(1)});
      expect(FilePackage.unzip(z).keys, ['ok/_book.md']);
    });
  });

  group('import', () {
    test('a book exported from one shelf imports into another and works there', () async {
      final files = await exportBook(electronicsShelf());
      final r = emptyShelf();
      final importer = Importer(r);
      final plan = await importer.plan(files);
      expect(plan.items.map((i) => (i.name, i.handbook, i.chapters, i.clash)), [('ESP32', false, 3, false), ('Install Arduino IDE', true, 3, false)]);
      final report = await importer.apply(plan, {});
      expect(report.added.map((a) => a.name), ['ESP32', 'Install Arduino IDE']);
      expect((await r.listBooks()).map((b) => b.name), ['ESP32', 'Install Arduino IDE']);
      expect(await r.chapterNames('ESP32'), ['Setup', 'First program', 'Wi-Fi connection']);
      final ref = (await r.references('ESP32', 'Setup', '1')).first;
      expect(ref.kind, LinkKind.handbook);
      expect(ref.missing, isFalse);
      expect(await r.storage.exists('ESP32/media/vid-0001.mp4'), isTrue);
    });

    test('book clash: Keep both names the new one ESP32 (2) and keeps links working', () async {
      final r = repoFor(electronicsShelf());
      final plan = await Importer(r).plan(await exportBook(electronicsShelf()));
      expect(plan.clashes.map((i) => i.name), ['ESP32', 'Install Arduino IDE']);
      expect(plan.items.first.defaultChoice, ClashChoice.keepBoth);
      expect(plan.items.last.defaultChoice, ClashChoice.useExisting);
      final report = await Importer(r).apply(plan, {});
      expect(report.renamed, [('ESP32', 'ESP32 (2)')]);
      expect(report.skipped, ['Install Arduino IDE']);
      expect((await r.listBooks()).map((b) => b.name), ['ESP32', 'ESP32 (2)', 'Install Arduino IDE']);
      final ref = (await r.references('ESP32 (2)', 'Setup', '1')).first;
      expect(ref.missing, isFalse);
      expect(ref.book, 'Install Arduino IDE');
    });

    test('handbook Keep both: the imported books link to the new name', () async {
      final r = repoFor(electronicsShelf());
      final importer = Importer(r);
      final plan = await importer.plan(await exportBook(electronicsShelf()));
      final report = await importer.apply(plan, {'ESP32': ClashChoice.keepBoth, 'Install Arduino IDE': ClashChoice.keepBoth});
      expect(report.renamed, [('ESP32', 'ESP32 (2)'), ('Install Arduino IDE', 'Install Arduino IDE (2)')]);
      expect(await r.storage.readText('ESP32 (2)/Setup.md'), contains('(../Install%20Arduino%20IDE%20%282%29/_book.md)'));
      // the books that were already here still link to the old handbook
      expect(await r.storage.readText('ESP32/Setup.md'), contains('(../Install%20Arduino%20IDE/_book.md)'));
      expect((await r.references('ESP32 (2)', 'Setup', '1')).first.missing, isFalse);
    });

    test('Replace deletes the current book and its progress', () async {
      final p = MemoryProgressStore();
      final s = electronicsShelf();
      final r = repoFor(s, p);
      await p.setDone('shelf', 'ESP32', 'Setup', '1', true);
      final plan = await Importer(r).plan(await exportBook(electronicsShelf()));
      await Importer(r).apply(plan, {'ESP32': ClashChoice.replace, 'Install Arduino IDE': ClashChoice.replace});
      expect((await r.listBooks()).map((b) => b.name), ['ESP32', 'Install Arduino IDE']);
      expect(await p.doneLabels('shelf', 'ESP32', 'Setup'), isEmpty);
    });

    test('a book from another shelf type keeps all its details', () async {
      final r = repoFor(watchShelf());
      final plan = await Importer(r).plan(await exportBook(electronicsShelf(), handbooks: false));
      await Importer(r).apply(plan, {});
      expect((await r.loadBookMeta('ESP32')).details['Clock'], '240 MHz');
      expect((await r.loadType()).name, 'Mechanical watches');
    });

    test('a zip whose top level is the book folder content uses the zip name', () async {
      final files = await exportBook(electronicsShelf(), handbooks: false);
      final flat = {for (final e in files.entries) if (e.key.startsWith('ESP32/')) e.key.substring(6): e.value};
      final plan = await Importer(emptyShelf()).plan(flat, fallbackName: 'My book.zip');
      expect(plan.items.single.name, 'My book');
    });

    test('nothing to import', () async {
      expect(() => Importer(emptyShelf()).plan({'notes.txt': Uint8List(1)}), throwsA(isA<ImportProblem>()));
    });
  });

  group('create', () {
    test('a book with details, cover and standard chapters', () async {
      final r = emptyShelf();
      await r.createBook('Pico',
          details: {'MCU': 'RP2040'},
          cover: Uint8List.fromList([1, 2, 3]),
          chapters: const [StandardChapter(name: 'Setup', description: 'Install the tools')]);
      final m = await r.loadBookMeta('Pico');
      expect(m.cover, 'media/img-0001.jpg');
      expect(m.chapters, ['Setup']);
      expect(m.details['MCU'], 'RP2040');
      expect((await r.loadChapter('Pico', 'Setup')).intro, 'Install the tools');
      expect(await r.storage.readText('Pico/_book.md'), contains('## Chapters'));
    });

    test('a handbook keeps its short description as the text of _book.md', () async {
      final r = emptyShelf();
      await r.createBook('Install Arduino IDE', handbook: true, intro: 'Windows, macOS, Linux');
      final m = await r.loadBookMeta('Install Arduino IDE');
      expect((m.handbook, m.intro), (true, 'Windows, macOS, Linux'));
    });

    test('a book name already used is refused', () async {
      final r = repoFor(electronicsShelf());
      expect(() => r.createBook('esp32'), throwsA(isA<NameException>()));
    });
  });
}
