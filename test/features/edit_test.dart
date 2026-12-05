import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/media_picker.dart';
import 'package:guidebook/app/services.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:guidebook/features/viewer/media_widgets.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show FakeMediaPicker, setup;
import 'follow_test.dart' show openSetup;

Future<(AppServices, MemoryStorage)> boot() async {
  final shelf = electronicsShelf();
  final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
  return (s, shelf);
}

Future<void> openEditChapter(WidgetTester t, AppServices s) async {
  await openSetup(t, s);
  await t.tap(find.byIcon(Icons.edit_outlined).first);
  await t.pumpAndSettle();
}

Future<void> save(WidgetTester t) async {
  await t.tap(find.text('Save'));
  await t.pumpAndSettle();
}

Future<void> openStep(WidgetTester t, String row) async {
  await t.tap(find.text(row));
  await t.pumpAndSettle();
}

PickedMedia photo() => PickedMedia(name: 'IMG_1.jpg', bytes: Uint8List.fromList([1, 2, 3]), isVideo: false, ext: 'jpg');

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    videoControllerFactory = (_, _, _) async => throw StateError('no video player in tests');
  });

  testWidgets('Edit chapter shows name, introduction, steps in order', (t) async {
    final (s, _) = await boot();
    await openEditChapter(t, s);
    expect(find.text('Edit chapter'), findsOneWidget);
    expect(find.text('ESP32 · Chapter 1'), findsOneWidget);
    expect(find.text('Hold and drag to reorder'), findsOneWidget);
    expect(find.text('1 · Install the Arduino IDE'), findsOneWidget);
    expect(find.text('2 · Choose one'), findsOneWidget);
    expect(find.text('2 ways · 2a and 2b'), findsOneWidget);
    expect(find.text('3 · Select the board and port'), findsOneWidget);
    expect(find.text('2 substeps'), findsOneWidget);
    expect(find.text('Add step'), findsOneWidget);
    expect(find.textContaining('as Setup.md', findRichText: true), findsOneWidget);
  });

  testWidgets('rename the chapter: file, links and the screen follow', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await t.enterText(find.byType(TextField).first, 'Setup 2');
    await t.pump();
    expect(find.textContaining('as Setup 2.md', findRichText: true), findsOneWidget);
    await save(t);
    expect(await shelf.exists('ESP32/Setup 2.md'), isTrue);
    expect(await shelf.exists('ESP32/Setup.md'), isFalse);
    expect(await shelf.readText('ESP32/First program.md'), contains('(Setup%202.md#3%20Select%20the%20board%20and%20port)'));
    expect((await shelf.readText('ESP32/_book.md')), contains('Setup 2'));
    expect(find.text('Setup 2'), findsWidgets); // the Chapter screen now shows the new name
  });

  testWidgets('a name that is already used is refused under the field', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await t.enterText(find.byType(TextField).first, 'First program');
    await save(t);
    expect(find.text('Already used'), findsOneWidget);
    expect(await shelf.exists('ESP32/Setup.md'), isTrue);
  });

  testWidgets('retitle a step: the chapter file and the links to it change', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    expect(find.text('Edit step 3'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Pick the board');
    await save(t); // step -> Edit chapter
    expect(find.text('3 · Pick the board'), findsOneWidget);
    expect(await shelf.readText('ESP32/Setup.md'), contains('## 3 Select the board and port')); // not written yet
    await save(t); // Edit chapter -> file
    expect(await shelf.readText('ESP32/Setup.md'), contains('## 3 Pick the board'));
    expect(await shelf.readText('ESP32/First program.md'), contains('#3%20Pick%20the%20board'));
  });

  testWidgets('closing the chapter editor with changes asks first and writes nothing', (t) async {
    final (s, shelf) = await boot();
    final before = await shelf.readText('ESP32/Setup.md');
    await openEditChapter(t, s);
    await t.enterText(find.byType(TextField).first, 'Other');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await t.tap(find.text('Discard'));
    await t.pumpAndSettle();
    expect(find.text('Edit chapter'), findsNothing);
    expect(await shelf.readText('ESP32/Setup.md'), before);
  });

  testWidgets('add a step, fill it in, save the chapter', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await t.tap(find.text('Add step'));
    await t.pumpAndSettle();
    expect(find.text('New step'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Upload a test sketch');
    await t.enterText(find.byKey(const Key('comment')), 'Press **Upload**.');
    await save(t);
    expect(find.text('4 · Upload a test sketch'), findsOneWidget);
    await save(t);
    final text = await shelf.readText('ESP32/Setup.md');
    expect(text, contains('## 4 Upload a test sketch\nPress **Upload**.'));
  });

  testWidgets('a new step closed without content disappears again', (t) async {
    final (s, shelf) = await boot();
    final before = await shelf.readText('ESP32/Setup.md');
    await openEditChapter(t, s);
    await t.tap(find.text('Add step'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('New step'), findsNothing);
    expect(find.textContaining('4 ·'), findsNothing);
    await save(t);
    expect(await shelf.readText('ESP32/Setup.md'), before);
  });

  testWidgets('delete a step: confirm, renumber, links follow', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '1 · Install the Arduino IDE');
    await t.tap(find.byIcon(Icons.delete_outline_rounded).first); // the top bar one
    await t.pumpAndSettle();
    expect(find.text('Delete this step?'), findsOneWidget);
    expect(find.text("The step, its substeps and its images will be deleted. This can't be undone."), findsOneWidget);
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(find.text('Edit chapter'), findsOneWidget);
    await save(t);
    final text = await shelf.readText('ESP32/Setup.md');
    expect(text, contains('## 1a Use the Boards Manager'));
    expect(text, contains('## 2 Select the board and port'));
    expect(await shelf.exists('ESP32/media/img-0001.jpg'), isFalse); // only step 1 used it
    expect(await shelf.exists('ESP32/media/img-0002.jpg'), isTrue);
    expect(await shelf.readText('ESP32/First program.md'), contains('#2%20Select%20the%20board%20and%20port'));
  });

  testWidgets('delete the chapter: confirm with the step count, file and book list change', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('Delete the chapter “Setup”?'), findsOneWidget);
    expect(find.text("Its 3 steps, their substeps and all their images will be deleted. This can't be undone."), findsOneWidget);
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(await shelf.exists('ESP32/Setup.md'), isFalse);
    expect(await shelf.readText('ESP32/_book.md'), isNot(contains('Setup')));
    expect(find.text('Edit chapter'), findsNothing);
    expect(find.text('First program'), findsWidgets); // back on the Book screen
  });

  testWidgets('step type: single becomes two ways, and back keeps the chosen one', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    await t.tap(find.byKey(const Key('way-chip')));
    await t.pumpAndSettle();
    expect(find.text('Step 3'), findsOneWidget);
    expect(find.text('Numbered 3.', findRichText: true), findsNothing);
    expect(find.text('One way to do it. Numbered 3.'), findsOneWidget);
    expect(find.text('Choosing One of several ways turns this step into 3a and adds an empty 3b next to it.', findRichText: true), findsOneWidget);
    await t.tap(find.text('One of several ways'));
    await t.pumpAndSettle();
    expect(find.text('Add another way'), findsOneWidget);
    expect(find.text('this step'), findsOneWidget);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Edit step 3a'), findsOneWidget);
    await save(t);
    await save(t);
    var text = await shelf.readText('ESP32/Setup.md');
    expect(text, contains('## 3a Select the board and port'));
    expect(text, contains('## 3b'));
    expect(await shelf.readText('ESP32/First program.md'), contains('#3a%20Select%20the%20board%20and%20port'));

    // back to a single step: asked which way stays
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await openStep(t, '3 · Choose one');
    await t.tap(find.byKey(const Key('way-chip')));
    await t.pumpAndSettle();
    await t.tap(find.text('Single step'));
    await t.pumpAndSettle();
    expect(find.text('Which way do you keep?'), findsOneWidget);
    await t.tap(find.byKey(const Key('keep-confirm')));
    await t.pumpAndSettle();
    expect(find.text('One way to do it. Numbered 3.'), findsOneWidget);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Edit step 3'), findsOneWidget);
    await save(t);
    await save(t);
    text = await shelf.readText('ESP32/Setup.md');
    expect(text, contains('## 3 Select the board and port'));
    expect(text, isNot(contains('## 3b')));
  });

  testWidgets('substeps: add one, edit it, they are numbered 2a.1...', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    expect(find.text('3.1 · Choose "ESP32 Dev Module"'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Add substep'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Add substep'));
    await t.pumpAndSettle();
    expect(find.text('New substep'), findsOneWidget);
    expect(find.text("A substep is the last level. It can't contain further substeps."), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Check the port');
    await save(t);
    expect(find.text('3.3 · Check the port'), findsOneWidget);
    await save(t); // step
    await save(t); // chapter
    expect(await shelf.readText('ESP32/Setup.md'), contains('### 3.3 Check the port'));
  });

  testWidgets('add a photo from the gallery; saving writes the file, cancelling removes it', (t) async {
    final (s, shelf) = await boot();
    final picker = s.media as FakeMediaPicker;
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    expect(find.text('No media'), findsOneWidget);
    picker.next.add(photo());
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
    expect(await shelf.exists('ESP32/media/img-0004.jpg'), isTrue);

    // cancel everything: the copied file goes again
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('Discard'));
    await t.pumpAndSettle();
    // the chapter editor itself has no changes, but it removes what the session copied
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('Edit chapter'), findsNothing);
    expect(await shelf.exists('ESP32/media/img-0004.jpg'), isFalse);

    // and now keep it
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await openStep(t, '3 · Select the board and port');
    picker.next.add(photo());
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    await save(t);
    await save(t);
    expect(await shelf.exists('ESP32/media/img-0004.jpg'), isTrue);
    expect(await shelf.readText('ESP32/Setup.md'), contains('## 3 Select the board and port\n![](media/img-0004.jpg)'));
  });

  testWidgets('a long video asks "Add this large video?"', (t) async {
    final (s, shelf) = await boot();
    final picker = s.media as FakeMediaPicker;
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    final video = PickedMedia(name: 'VID_1.mp4', bytes: Uint8List(10), isVideo: true, duration: const Duration(minutes: 3, seconds: 2), ext: 'mp4');
    picker.next.add(video);
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    expect(find.text('Add this large video?'), findsOneWidget);
    expect(find.text('3:02 · 10 B'), findsOneWidget);
    expect(find.text('VID_1.mp4'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('No media'), findsOneWidget);
    expect(await shelf.exists('ESP32/media/vid-0002.mp4'), isFalse);

    picker.next.add(video);
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add video'));
    await t.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
    expect(await shelf.exists('ESP32/media/vid-0002.mp4'), isTrue);
  });

  testWidgets('a short video is added without asking', (t) async {
    final (s, shelf) = await boot();
    final picker = s.media as FakeMediaPicker;
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    picker.next.add(PickedMedia(name: 'a.mp4', bytes: Uint8List(10), isVideo: true, duration: const Duration(seconds: 24), ext: 'mp4'));
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    expect(find.text('Add this large video?'), findsNothing);
    expect(find.text('1 item'), findsOneWidget);
    expect(await shelf.exists('ESP32/media/vid-0002.mp4'), isTrue);
  });

  testWidgets('remove a photo from a step asks first', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '1 · Install the Arduino IDE');
    expect(find.text('1 item'), findsOneWidget);
    await t.tap(find.byKey(const Key('remove-media')));
    await t.pumpAndSettle();
    expect(find.text('Remove this image?'), findsOneWidget);
    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(find.text('No media'), findsOneWidget);
    await save(t);
    await save(t);
    expect(await shelf.exists('ESP32/media/img-0001.jpg'), isFalse);
    expect(await shelf.readText('ESP32/Setup.md'), isNot(contains('img-0001')));
  });

  testWidgets('link picker: choose a handbook chapter, the link goes into the comment', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    await t.tap(find.byIcon(Icons.link_rounded));
    await t.pumpAndSettle();
    expect(find.text('Insert a link'), findsOneWidget);
    expect(find.text('Goes at the cursor in the comment of step 3'), findsOneWidget);
    expect(find.text('Search handbooks and chapters'), findsOneWidget);
    await t.tap(find.byKey(const Key('target-Install Arduino IDE')));
    await t.pumpAndSettle();
    expect(find.text('Whole handbook · reader picks a chapter'), findsOneWidget);
    expect(find.byKey(const Key('will-insert')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('will-insert'))) as Text).data, '[Install Arduino IDE](../Install%20Arduino%20IDE/_book.md)');
    await t.tap(find.byKey(const Key('chapter-Windows')));
    await t.pumpAndSettle();
    expect((t.widget(find.byKey(const Key('will-insert'))) as Text).data, '[Windows](../Install%20Arduino%20IDE/Windows.md)');
    await t.tap(find.text('Insert link'));
    await t.pumpAndSettle();
    expect(find.text('References · 1'), findsNothing); // the list says "REFERENCES · 1"
    expect(find.text('REFERENCES · 1'), findsOneWidget);
    await save(t);
    await save(t);
    expect(await shelf.readText('ESP32/Setup.md'), contains('[Windows](../Install%20Arduino%20IDE/Windows.md)'));
  });

  testWidgets('comment buttons write Markdown', (t) async {
    final (s, _) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    final field = find.byKey(const Key('comment'));
    await t.enterText(field, 'hello');
    final ctl = (t.widget(field) as TextField).controller!;
    ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await t.tap(find.byIcon(Icons.format_bold_rounded));
    await t.pump();
    expect(ctl.text, '**hello**');
    ctl.text = 'one\ntwo';
    ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 7);
    await t.tap(find.byIcon(Icons.format_list_bulleted_rounded));
    await t.pump();
    expect(ctl.text, '- one\n- two');
    ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 11);
    await t.tap(find.byIcon(Icons.code_rounded));
    await t.pump();
    expect(ctl.text, '```\n- one\n- two\n```');
  });

  testWidgets('edit from the step viewer saves to the file straight away', (t) async {
    final (s, shelf) = await boot();
    await openSetup(t, s);
    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    expect(find.text('Edit step 1'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Install the IDE');
    await save(t);
    expect(await shelf.readText('ESP32/Setup.md'), contains('## 1 Install the IDE'));
    expect(find.text('Edit step 1'), findsNothing);
  });

  testWidgets('nothing about progress or drawings is written into the shelf', (t) async {
    final (s, shelf) = await boot();
    await openEditChapter(t, s);
    await openStep(t, '3 · Select the board and port');
    await save(t);
    await save(t);
    for (final f in await shelf.listFilesRecursive('')) {
      expect(f.contains('.strokes') || f.endsWith('.orig') || f.contains('progress'), isFalse, reason: f);
    }
  });
}
