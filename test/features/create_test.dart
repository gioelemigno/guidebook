import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/media_picker.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/type_codec.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show FakeMediaPicker, launch, setup;

Future<void> tapText(WidgetTester t, String text) async {
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

/// Types into a field: tap first so the keyboard connection moves to it.
Future<void> typeInto(WidgetTester t, Finder f, String text) async {
  await t.tap(f);
  await t.pump();
  await t.enterText(f, text);
  await t.pump();
}

Future<void> tapIcon(WidgetTester t, IconData icon) async {
  await t.tap(find.byIcon(icon).first);
  await t.pumpAndSettle();
}

Future<void> openShelf(WidgetTester t, String name) async {
  await tapText(t, name);
}

/// A shelf with nothing in it, of the Board programming type.
MemoryStorage emptyBoards() => MemoryStorage.withFiles({'.guidebook/type.yaml': boardType});

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('New bookshelf: name, type, creates the folder with a copy of the type', (t) async {
    final (s, f) = await setup(shelves: {'root/Watches': watchShelf()});
    await launch(t, s);
    await tapText(t, 'Add a bookshelf');
    expect(find.text('Open a bookshelf folder'), findsOneWidget);
    await tapText(t, 'New bookshelf');
    expect(find.text('Becomes the folder name: ', findRichText: true), findsNothing);
    expect(find.textContaining('Guidebook/…', findRichText: true), findsOneWidget);
    expect(find.text('Board programming'), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Electronic boards');
    await t.pump();
    expect(find.textContaining('Guidebook/Electronic boards', findRichText: true), findsOneWidget);
    await tapText(t, 'Software');
    await tapText(t, 'Create bookshelf');
    // the new shelf opens, empty
    expect(find.text('No books yet'), findsOneWidget);
    expect(find.text('Shelf type · Software'), findsOneWidget);
    final made = f.shelves['root/Electronic boards']!;
    expect(TypeCodec.parse(await made.readText('.guidebook/type.yaml'), file: 't'), (await s.types.find('Software'))!);
  });

  testWidgets('New bookshelf: a name already used is refused', (t) async {
    final (s, _) = await setup(shelves: {'root/Watches': watchShelf()});
    await launch(t, s);
    await tapText(t, 'Add a bookshelf');
    await tapText(t, 'New bookshelf');
    await typeInto(t, find.byType(TextField).first, 'watches');
    await tapText(t, 'Create bookshelf');
    expect(find.text('Already used'), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Bad/name');
    await tapText(t, 'Create bookshelf');
    expect(find.textContaining("These characters can't be used"), findsOneWidget);
  });

  testWidgets('New book: details, cover and the standard chapters; then Book empty', (t) async {
    final shelf = emptyBoards();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    (s.media as FakeMediaPicker).next.add(PickedMedia(name: 'pico.jpg', bytes: Uint8List.fromList([1, 2, 3]), isVideo: false, ext: 'jpg'));
    await launch(t, s);
    await openShelf(t, 'Electronic boards');
    expect(find.text('No books yet'), findsOneWidget);
    await tapText(t, 'Add a book or handbook');
    expect(find.text('New book or handbook'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
    await tapText(t, 'Book');
    expect(find.text('New book'), findsOneWidget);
    expect(find.text('Details · from the shelf type'.toUpperCase()), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Raspberry Pi Pico');
    await tapText(t, 'Gallery');
    expect(find.text('pico.jpg'), findsOneWidget);
    await typeInto(t, find.byType(TextField).at(1), 'RP2040 dual core');
    await tapText(t, '3.3 V');
    await tapText(t, 'Add the standard chapters');
    await tapText(t, 'Create book');
    // Book screen of the new book
    expect(find.text('Raspberry Pi Pico'), findsWidgets);
    expect(find.text('RP2040 dual core'), findsOneWidget);
    expect(find.text('Setup'), findsOneWidget);
    final meta = await repoFor(shelf).loadBookMeta('Raspberry Pi Pico');
    expect(meta.details, {'MCU': 'RP2040 dual core', 'Voltage': '3.3 V'});
    expect(meta.cover, 'media/img-0001.jpg');
    expect(meta.chapters, ['Setup', 'First program']);
    expect(await shelf.readText('Raspberry Pi Pico/_book.md'), contains('## Chapters'));
  });

  testWidgets('New book: name already used shows the board message', (t) async {
    final (s, _) = await setup(shelves: {'root/Electronic boards': electronicsShelf()});
    await launch(t, s);
    await openShelf(t, 'Electronic boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Book');
    await typeInto(t, find.byType(TextField).first, 'ESP32');
    await tapText(t, 'Create book');
    expect(find.text('Already used in Electronic boards. Choose another name.'), findsOneWidget);
    // closing with input asks to discard
    await tapIcon(t, Icons.close_rounded);
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tapText(t, 'Discard');
  });

  testWidgets('New handbook: short description is the text of _book.md; no chapters yet', (t) async {
    final shelf = emptyBoards();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await openShelf(t, 'Electronic boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Handbook');
    expect(find.text('New handbook'), findsOneWidget);
    expect(find.text('Shared by every book on this shelf. You add chapters and steps after creating it.'), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Install Arduino IDE');
    await typeInto(t, find.byType(TextField).at(1), 'Windows, macOS, Linux');
    await tapText(t, 'Create handbook');
    expect(find.text('Install Arduino IDE'), findsWidgets);
    expect(find.text('Windows, macOS, Linux'), findsOneWidget);
    final m = await repoFor(shelf).loadBookMeta('Install Arduino IDE');
    expect((m.handbook, m.intro), (true, 'Windows, macOS, Linux'));
  });

  testWidgets('New chapter: name rules, the file name, then the empty chapter and its first step', (t) async {
    final shelf = emptyBoards();
    await repoFor(shelf).createBook('Pico');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await openShelf(t, 'Electronic boards');
    await tapText(t, 'Pico');
    expect(find.text('No chapters yet'), findsOneWidget);
    await tapText(t, 'Add chapter');
    expect(find.text('Pico · Chapter 1'), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Blink #1');
    await tapText(t, 'Create chapter');
    expect(find.text("These characters can't be used: #"), findsOneWidget);
    expect(find.text(nameRuleForTest), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Blink the onboard LED');
    await t.pump();
    final intro = find.widgetWithText(TextField, 'Say what this chapter achieves. Markdown works here.');
    await t.tap(intro);
    await t.pump();
    await t.enterText(intro, 'Make the LED blink.');
    await t.pump();
    await tapText(t, 'Create chapter');
    // ChapterEmpty
    expect(find.text('Pico · Chapter 1'), findsOneWidget);
    expect(find.text('Make the LED blink.'), findsOneWidget);
    expect(find.text('No steps yet'), findsOneWidget);
    await tapText(t, 'Add step');
    expect(find.text('New step'), findsOneWidget);
    await typeInto(t, find.byType(TextField).first, 'Create a new sketch');
    await t.pump();
    await tapText(t, 'Save');
    expect(find.text('1 · Create a new sketch'), findsOneWidget);
    expect(find.text('Start at step 1'), findsOneWidget);
    expect(find.text('Add step'), findsOneWidget); // ChapterOneStep
    expect(await shelf.readText('Pico/Blink the onboard LED.md'), contains('## 1 Create a new sketch'));
    expect((await repoFor(shelf).loadBookMeta('Pico')).chapters, ['Blink the onboard LED']);
  });

  testWidgets('Add a standard chapter keeps its description as the introduction', (t) async {
    final shelf = emptyBoards();
    await repoFor(shelf).createBook('Pico');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await openShelf(t, 'Electronic boards');
    await tapText(t, 'Pico');
    await tapText(t, 'Add a standard chapter from the shelf type');
    expect(find.text('Add a standard chapter'), findsOneWidget);
    expect(find.textContaining('Tap one to add it to Pico'), findsOneWidget);
    await tapText(t, 'First program');
    expect((await repoFor(shelf).loadChapter('Pico', 'First program')).intro, isNotEmpty);
  });

  testWidgets('Import: a book exported from one shelf comes into another, clash asks, handbook kept', (t) async {
    final source = electronicsShelf();
    final zip = FilePackage.zip(await Exporter(repoFor(source), shelfName: 'Electronic boards')
        .build(const ExportRequest(ExportScope.book, book: 'ESP32')));
    final target = emptyBoards();
    final (s, f) = await setup(shelves: {'root/Other boards': target});
    f
      ..nextFile = const PickedFile(uri: 'u://esp32.zip', name: 'ESP32.zip')
      ..files['u://esp32.zip'] = zip;
    await launch(t, s);
    await openShelf(t, 'Other boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Import');
    expect(find.text('Imported'), findsOneWidget);
    await tapText(t, 'Open');
    expect(find.text('ESP32'), findsWidgets);
    expect(await target.exists('ESP32/_book.md'), isTrue);
    expect(await target.exists('Install Arduino IDE/_book.md'), isTrue);
    // import again: the book clashes
    await tapIcon(t, Icons.arrow_back_ios_new_rounded);
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Import');
    expect(find.text('ESP32 is already in Other boards'), findsOneWidget);
    await tapText(t, 'Keep both');
    await tapText(t, 'Import');
    expect(find.text('Install Arduino IDE is already here'), findsOneWidget);
    await tapText(t, 'Import'); // keeps the handbook it has
    await tapText(t, 'Open');
    expect(await target.exists('ESP32 (2)/_book.md'), isTrue);
  });

  testWidgets('Import: a file that is not a Guidebook export is refused', (t) async {
    final (s, f) = await setup(shelves: {'root/Other boards': emptyBoards()});
    f
      ..nextFile = const PickedFile(uri: 'u://bad.zip', name: 'bad.zip')
      ..files['u://bad.zip'] = Uint8List.fromList([1, 2, 3]);
    await launch(t, s);
    await openShelf(t, 'Other boards');
    await tapText(t, 'Add a book or handbook');
    await tapText(t, 'Import');
    expect(find.text("This file can't be imported"), findsOneWidget);
  });
}


const nameRuleForTest = "Up to 80 characters. Letters, numbers, spaces and - _ . , ( ) & ' +";
