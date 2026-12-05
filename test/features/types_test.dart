import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/services.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/type_codec.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show launch, setup;

Future<(AppServices, MemoryStorage)> boot() async {
  final shelf = electronicsShelf();
  final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
  return (s, shelf);
}

Future<void> openTypes(WidgetTester t, AppServices s) async {
  await launch(t, s);
  await t.tap(find.text('Shelf types'));
  await t.pumpAndSettle();
}

Future<void> openType(WidgetTester t, AppServices s, String name) async {
  await openTypes(t, s);
  await t.tap(find.text(name));
  await t.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  group('TypeLibrary', () {
    test('the three starting types are written once', () async {
      final (s, _) = await boot();
      expect((await s.types.list()).map((x) => x.name), ['Board programming', 'Mechanical watches', 'Software']);
      await s.types.delete('Software');
      expect((await s.types.list()).map((x) => x.name), ['Board programming', 'Mechanical watches']);
    });

    test('names are checked and create rejects a used one', () async {
      final (s, _) = await boot();
      expect(await s.types.checkName(''), 'Enter a name');
      expect(await s.types.checkName('board programming'), 'Already used');
      expect(await s.types.checkName('Cameras'), isNull);
      expect(() => s.types.create(const ShelfType(name: 'Software')), throwsArgumentError);
      await s.types.create(const ShelfType(name: ' Cameras ', accent: 'coral'));
      expect((await s.types.find('Cameras'))!.accent, 'coral');
    });

    test('updateShelves writes type.yaml into the shelves that use the type, books untouched', () async {
      final (s, shelf) = await boot();
      final book = await shelf.readText('ESP32/_book.md');
      final t = (await s.types.find('Board programming'))!;
      final changed = ShelfType(
        name: t.name,
        accent: 'coral',
        icon: t.icon,
        fields: [...t.fields, const FieldDef(name: 'RAM', description: 'Memory')],
        chapters: t.chapters,
      );
      await s.types.save(changed);
      expect(await shelf.readText('.guidebook/type.yaml'), isNot(contains('RAM')), reason: 'saving the type does not touch shelves');
      expect(await s.types.updateShelves(changed), 1);
      final copy = TypeCodec.parse(await shelf.readText('.guidebook/type.yaml'), file: 'type.yaml');
      expect(copy, changed);
      expect(await shelf.readText('ESP32/_book.md'), book);
    });
  });

  testWidgets('Library row opens Shelf types with counts and who uses each', (t) async {
    final (s, _) = await boot();
    await openTypes(t, s);
    expect(find.text('Templates for your bookshelves. Each shelf points to one type.'), findsOneWidget);
    expect(find.text('5 book fields · 3 standard chapters'), findsOneWidget);
    expect(find.text('Used by 1 shelf · Electronic boards'), findsOneWidget);
    expect(find.text('Not used by any shelf'), findsNWidgets(2));
    expect(find.text('New shelf type'), findsOneWidget);
  });

  testWidgets('edit a field, leave, "Update 1 bookshelf?" -> Update writes the shelf copy', (t) async {
    final (s, shelf) = await boot();
    await openType(t, s, 'Board programming');
    expect(find.text('Shelf type · template for your bookshelves'), findsOneWidget);
    await scrollTo(t, find.text('Electronic boards')); // used by
    expect(find.text('Bookshelf · 1 book · 1 handbook'), findsOneWidget);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    expect(find.text('Edit field'), findsOneWidget);
    expect(find.text('Book detail · Board programming'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), 'The chip');
    await tapText(t, 'Save');
    expect(find.text('The chip'), findsOneWidget);
    expect((await s.types.find('Board programming'))!.fields.first.description, 'The chip');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    expect(find.text('Update 1 bookshelf?'), findsOneWidget);
    expect(find.text('Books already in it keep their details.'), findsOneWidget);
    await tapText(t, 'Update');
    expect(find.text('Shelf types'), findsWidgets);
    expect(await shelf.readText('.guidebook/type.yaml'), contains('The chip'));
  });

  testWidgets('"Not now" leaves the shelf copy as it was', (t) async {
    final (s, shelf) = await boot();
    await openType(t, s, 'Board programming');
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), 'Other words');
    await tapText(t, 'Save');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    await tapText(t, 'Not now');
    expect(await shelf.readText('.guidebook/type.yaml'), isNot(contains('Other words')));
    expect((await s.types.find('Board programming'))!.fields.first.description, 'Other words');
  });

  testWidgets('no question when nothing changed or no shelf uses the type', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Software');
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Release');
    await tapText(t, 'Save');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    expect(find.textContaining('Update'), findsNothing);
    expect(find.text('Shelf types'), findsWidgets);
    expect((await s.types.find('Software'))!.fields.first.name, 'Release');
  });

  testWidgets('field editor: choice options, validation, delete with confirm', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Board programming');
    // Voltage is a choice
    await t.tap(find.byIcon(Icons.edit_outlined).at(3));
    await t.pumpAndSettle();
    expect(find.text('2 choices'), findsOneWidget);
    expect(find.text('Add an option'), findsOneWidget);
    await tapText(t, 'Add an option');
    await t.enterText(find.byType(TextField).last, '1.8 V');
    await t.pump();
    expect(find.text('3 choices'), findsOneWidget);
    // a name that another field has
    await t.enterText(find.byType(TextField).first, 'clock');
    await tapText(t, 'Save');
    expect(find.text('Already used'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Voltage');
    await tapText(t, 'Save');
    expect((await s.types.find('Board programming'))!.fields[3].options, ['3.3 V', '5 V', '1.8 V']);
    // delete MCU
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('Delete the field “MCU”?'), findsOneWidget);
    expect(find.text("It will be removed from the shelf type Board programming. This can't be undone."), findsOneWidget);
    await tapText(t, 'Cancel');
    expect(find.text('Edit field'), findsOneWidget);
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    await tapText(t, 'Delete');
    expect((await s.types.find('Board programming'))!.fields.map((f) => f.name), ['Clock', 'Flash', 'Voltage', 'Connectivity']);
  });

  testWidgets('a choice field needs an option', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Software');
    await t.ensureVisible(find.text('Add a field').first);
    await t.tap(find.text('Add a field').first);
    await t.pumpAndSettle();
    expect(find.text('New field'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Licence');
    await tapText(t, 'Choice');
    await tapText(t, 'Save');
    expect(find.text('Add at least one option'), findsOneWidget);
    await tapText(t, 'Add an option');
    await t.enterText(find.byType(TextField).last, 'MIT');
    await tapText(t, 'Save');
    final f = (await s.types.find('Software'))!.fields.last;
    expect((f.name, f.type), ('Licence', FieldType.choice));
    expect(f.options, ['MIT']);
  });

  testWidgets('standard chapters: add, edit, delete', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Software');
    await tapText(t, 'Add a chapter');
    expect(find.text('Standard chapter · Software'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Settings');
    await t.enterText(find.byType(TextField).last, 'Every option');
    await tapText(t, 'Save');
    expect((await s.types.find('Software'))!.chapters.map((c) => c.name), ['Getting started', 'Settings']);
    await t.tap(find.byIcon(Icons.edit_outlined).last);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('Delete the standard chapter “Settings”?'), findsOneWidget);
    await tapText(t, 'Delete');
    expect((await s.types.find('Software'))!.chapters.map((c) => c.name), ['Getting started']);
  });

  testWidgets('look: colour and icon are saved in the type', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Software');
    await scrollTo(t, find.bySemanticsLabel('Colour coral'));
    await t.tap(find.bySemanticsLabel('Colour coral'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Icon book'));
    await t.pumpAndSettle();
    final ty = (await s.types.find('Software'))!;
    expect((ty.accent, ty.icon), ('coral', 'book'));
  });

  testWidgets('New shelf type: name is checked, nothing exists until Save', (t) async {
    final (s, _) = await boot();
    await openTypes(t, s);
    await tapText(t, 'New shelf type');
    expect(find.text('Shelf types'), findsWidgets);
    await tapText(t, 'Save');
    expect(find.text('Enter a name'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'software');
    await tapText(t, 'Save');
    expect(find.text('Already used'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Cameras');
    await tapText(t, 'Add a field');
    await t.enterText(find.byType(TextField).first, 'Lens');
    await tapText(t, 'Save');
    await tapText(t, 'Save');
    expect(find.text('Cameras'), findsOneWidget);
    expect((await s.types.find('Cameras'))!.fields.map((f) => f.name), ['Lens']);
  });

  testWidgets('closing the new type form asks to discard', (t) async {
    final (s, _) = await boot();
    await openTypes(t, s);
    await tapText(t, 'New shelf type');
    await t.enterText(find.byType(TextField).first, 'Cameras');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tapText(t, 'Discard');
    expect(await s.types.find('Cameras'), isNull);
  });

  testWidgets('Duplicate type: a copy with the same fields and chapters', (t) async {
    final (s, _) = await boot();
    await openType(t, s, 'Board programming');
    await scrollTo(t, find.text('Duplicate type'));
    await tapText(t, 'Duplicate type');
    expect(find.text('Copy of Board programming'), findsOneWidget);
    expect(find.text('MCU'), findsOneWidget);
    await tapText(t, 'Save');
    final copy = (await s.types.find('Board programming copy'))!;
    final orig = (await s.types.find('Board programming'))!;
    expect(copy.fields, orig.fields);
    expect(copy.chapters, orig.chapters);
    expect(copy.accent, orig.accent);
    expect(find.text('Board programming copy'), findsOneWidget);
  });

  testWidgets('delete a type: confirm; the shelf keeps its copy', (t) async {
    final (s, shelf) = await boot();
    await openType(t, s, 'Board programming');
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('Delete the shelf type “Board programming”?'), findsOneWidget);
    await tapText(t, 'Delete');
    expect(await s.types.find('Board programming'), isNull);
    expect(await shelf.exists('.guidebook/type.yaml'), isTrue);
    expect(find.text('Mechanical watches'), findsOneWidget);
  });
}
