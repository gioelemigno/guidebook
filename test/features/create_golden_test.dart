import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

import '../data/fixtures.dart';
import '../helpers/disk_guide.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' as b;
import 'create_test.dart' show tapText, tapIcon, typeInto;
import 'follow_golden_test.dart' show loadExample;

/// Screenshots of the M7/M8 screens (create, empty states, import, export,
/// built-in shelf) at 390x844 like the boards in `screens/electronics/`.
/// Regenerate with `./dev.sh test test/features/create_golden_test.dart --update-goldens`.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../goldens/$name.png'));
  }

  testWidgets('first run and empty states', (t) async {
    final (s, _) = await b.setup(shelves: {}, guide: DiskGuide());
    await b.launch(t, s);
    await shot(t, 'main_first_run');
    await tapText(t, 'Application software');
    await shot(t, 'shelf_guide');
    await tapText(t, 'Guidebook');
    await shot(t, 'handbook_guide');
  });

  testWidgets('empty library and empty shelf', (t) async {
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': MemoryStorage.withFiles({'.guidebook/type.yaml': boardType})});
    await b.launch(t, s);
    await tapText(t, 'Electronic boards');
    await shot(t, 'shelf_empty');
    await tapText(t, 'Add a book or handbook');
    await shot(t, 'new_kind');
  });

  testWidgets('empty library', (t) async {
    final (s, _) = await b.setup(shelves: {});
    await b.launch(t, s);
    await shot(t, 'main_empty');
    await tapText(t, 'Add a bookshelf');
    await shot(t, 'new_shelf_kind');
    await tapText(t, 'New bookshelf');
    await shot(t, 'new_shelf');
  });

  testWidgets('new book, new handbook, errors', (t) async {
    final shelf = await loadExample('Electronic boards');
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Book');
    await shot(t, 'new_book');
    await typeInto(t, find.byType(TextField).first, 'ESP32');
    await tapText(t, 'Create book');
    await shot(t, 'new_book_error');
    await tapIcon(t, Icons.close_rounded);
    await tapText(t, 'Discard');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Handbook');
    await shot(t, 'new_handbook');
  });

  testWidgets('empty book, new chapter, empty chapter, new step', (t) async {
    final shelf = MemoryStorage.withFiles({'.guidebook/type.yaml': boardType});
    await repoFor(shelf).createBook('Raspberry Pi Pico', details: {'MCU': 'RP2040 dual core', 'Voltage': '3.3 V'});
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'Raspberry Pi Pico');
    await shot(t, 'book_empty');
    await tapText(t, 'Add a standard chapter from the shelf type');
    await shot(t, 'book_empty_chapters');
    await t.tapAt(const Offset(20, 40));
    await t.pumpAndSettle();
    await tapText(t, 'Add chapter');
    await shot(t, 'new_chapter');
    await typeInto(t, find.byType(TextField).first, 'Blink #1');
    await tapText(t, 'Create chapter');
    await shot(t, 'new_chapter_error');
    await typeInto(t, find.byType(TextField).first, 'Blink the onboard LED');
    await tapText(t, 'Create chapter');
    await shot(t, 'chapter_empty');
    await tapText(t, 'Add step');
    await shot(t, 'new_step');
  });

  testWidgets('export', (t) async {
    final shelf = await loadExample('Electronic boards');
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'ESP32');
    await tapIcon(t, Icons.ios_share_rounded);
    await shot(t, 'export');
    await tapText(t, 'Include linked handbooks');
    await shot(t, 'export_no_linked');
  });

  testWidgets('import dialogs', (t) async {
    final source = await loadExample('Electronic boards');
    final zip = FilePackage.zip(await Exporter(repoFor(source), shelfName: 'Electronic boards')
        .build(const ExportRequest(ExportScope.book, book: 'ESP32')));
    final target = await loadExample('Electronic boards');
    final (s, f) = await b.setup(shelves: {'root/Electronic boards': target});
    f
      ..nextFile = const PickedFile(uri: 'u://a.zip', name: 'ESP32.zip')
      ..files['u://a.zip'] = zip;
    await b.launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Import');
    await shot(t, 'clash_book');
    await tapText(t, 'Replace');
    await tapText(t, 'Import');
    await shot(t, 'clash_replace');
    await tapText(t, 'Cancel');
    await tapText(t, 'Keep both');
    await tapText(t, 'Import');
    await shot(t, 'clash_handbook');
    await tapText(t, 'Import');
    await tapText(t, 'Import');
    await shot(t, 'import_done');
  });

  testWidgets('pick a shelf type for a plain folder', (t) async {
    final plain = MemoryStorage.withFiles({'Notes/Intro.md': '## 1 Hello\n', 'Notes2/A.md': '## 1 A\n'});
    final (s, f) = await b.setup(shelves: {'root/Electronic boards': await loadExample('Electronic boards'), 'other/Obsidian vault': plain});
    f.nextPick = const PickedFolder(uri: 'other/Obsidian vault', name: 'Obsidian vault');
    await b.launch(t, s);
    await tapIcon(t, Icons.settings_outlined);
    await tapText(t, 'Open a bookshelf folder');
    await shot(t, 'pick_shelf_type');
  });
}
