import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/app.dart';
import 'package:guidebook/app/media_picker.dart';
import 'package:guidebook/app/services.dart';
import 'package:guidebook/app/settings_store.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';

/// Folder access over memory: [folders] are reachable handles, subfolders of
/// 'root' are listed from [shelves].
class FakeFolders implements FolderAccess {
  FakeFolders(this.shelves);
  final Map<String, MemoryStorage> shelves; // uri -> content
  final reachable = <String>{'root'};
  PickedFolder? nextPick;

  @override
  Future<PickedFolder?> pickFolder({String? startAt}) async => nextPick;

  /// Folders made by [createFolder] (also reachable and listed under 'root').
  PickedFile? nextFile;
  final files = <String, Uint8List>{};

  @override
  Future<PickedFolder> createFolder(String parentUri, String name) async {
    final uri = '$parentUri/$name';
    shelves.putIfAbsent(uri, MemoryStorage.new);
    return PickedFolder(uri: uri, name: name);
  }

  @override
  Future<void> deleteFolder(String uri) async => shelves.remove(uri);

  @override
  Future<PickedFile?> pickFile() async => nextFile;

  @override
  Future<Uint8List> readFile(String uri) async => files[uri]!;

  @override
  Future<List<PickedFolder>> subfolders(String uri) async => uri == 'root'
      ? [for (final u in shelves.keys) PickedFolder(uri: u, name: u.split('/').last)]
      : [];

  @override
  Future<bool> isReachable(String uri) async => reachable.contains(uri) || shelves.containsKey(uri) && !_gone.contains(uri);
  final _gone = <String>{};
  void lose(String uri) {
    _gone.add(uri);
    shelves.remove(uri); // no longer listed in the root
  }
}

const fiveFieldType = '''name: Board programming
accent: green
icon: chip
fields:
  - name: MCU
    type: text
  - name: Clock
    type: text
  - name: Flash
    type: text
  - name: Voltage
    type: choice
    options: [3.3 V, 5 V]
  - name: Connectivity
    type: text
chapters:
  - name: Setup
  - name: First program
  - name: Flashing and serial monitor
''';

Future<(AppServices, FakeFolders)> setup({Map<String, MemoryStorage>? shelves, GuideSource? guide, bool root = true}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final s = shelves ?? {'root/Electronic boards': electronicsShelf(), 'root/Watches': watchShelf()};
  for (final st in s.values) {
    if (await st.exists('ESP32')) await st.writeText('.guidebook/type.yaml', fiveFieldType);
  }
  final folders = FakeFolders(s);
  final services = AppServices(
    progress: MemoryProgressStore(),
    drawings: MemoryDrawingStore(),
    typeStore: MemoryTypeStore(),
    media: FakeMediaPicker(),
    indexer: ShelfIndexer(MemoryIndexCache()),
    folders: folders,
    registry: ShelfRegistry(prefs),
    settings: SettingsStore(prefs),
    storageFactory: (uri) => s.putIfAbsent(uri, MemoryStorage.new),
    guideSource: guide ?? const _NoGuideForTests(),
  );
  if (root) await services.registry.setRoot('root', 'Guidebook');
  return (services, folders);
}

Future<void> launch(WidgetTester t, AppServices s) async {
  t.view.physicalSize = const Size(390 * 2, 844 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(AppScope(services: s, child: const GuidebookApp()));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('Library lists shelves found in the folder, with type, counts', (t) async {
    final (s, _) = await setup();
    await launch(t, s);
    expect(find.text('Electronic boards'), findsOneWidget);
    expect(find.text('Type · Board programming'), findsOneWidget);
    expect(find.textContaining('1 book', findRichText: true), findsNWidgets(2)); // electronics + watches
    expect(find.textContaining('1 handbook', findRichText: true), findsOneWidget);
    expect(find.text('Watches'), findsOneWidget);
    expect(find.text('Add a bookshelf'), findsOneWidget);
    expect(find.text('3 templates for your bookshelves'), findsOneWidget);
  });

  testWidgets('empty Library when nothing is known', (t) async {
    final (s, _) = await setup(shelves: {});
    await launch(t, s);
    expect(find.text('No bookshelves yet'), findsOneWidget);
    expect(find.text('Restore the Guidebook guide'), findsOneWidget);
  });

  testWidgets('a shelf whose folder is gone shows "Folder not found"', (t) async {
    final (s, f) = await setup();
    await s.library.scan(); // remembers both shelves
    f.lose('root/Watches');
    await launch(t, s);
    expect(find.text('Folder not found'), findsOneWidget);
    expect(find.text('Choose the folder again'), findsOneWidget);
    expect(find.text('Electronic boards'), findsOneWidget);
    // choosing again keeps the same shelf id (progress follows)
    final before = s.registry.shelves.firstWhere((r) => r.name == 'Watches');
    f.shelves['root/Watches2'] = watchShelf();
    f.nextPick = const PickedFolder(uri: 'root/Watches2', name: 'Watches2');
    await t.tap(find.text('Choose the folder again'));
    await t.pumpAndSettle();
    final after = s.registry.shelves.firstWhere((r) => r.id == before.id);
    expect(after.uri, 'root/Watches2');
  });

  testWidgets('shelf -> book -> details; handbook with Linked from', (t) async {
    final (s, _) = await setup();
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    expect(find.text('Shelf type · Board programming'), findsOneWidget);
    expect(find.text('ESP32-WROOM-32 · 240 MHz · 4 MB'), findsOneWidget);
    expect(find.text('3 chapters · linked 1×'), findsOneWidget);

    await t.tap(find.text('Install Arduino IDE'));
    await t.pumpAndSettle();
    expect(find.text('Handbook'), findsOneWidget);
    expect(find.text('ESP32 · Setup'), findsOneWidget);
    expect(find.text('Step 1'), findsOneWidget);
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();

    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    expect(find.text('240 MHz'), findsOneWidget);
    expect(find.text('Fields come from the shelf type.'), findsOneWidget);
    expect(find.text('3 steps · not started'), findsWidgets);
  });

  testWidgets('edit details saves, keeps unknown keys, asks before discarding', (t) async {
    final shelf = electronicsShelf();
    await shelf.writeText('ESP32/_book.md', esp32Book.replaceFirst('---\n', '---\ntags: [esp]\n'));
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();
    expect(find.text('Edit details'), findsOneWidget);

    // change, then close -> asks, keep editing
    await t.enterText(find.byType(TextField).first, 'ESP32-S3');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await t.tap(find.text('Keep editing'));
    await t.pumpAndSettle();

    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    final text = await shelf.readText('ESP32/_book.md');
    expect(text, contains('MCU: ESP32-S3'));
    expect(text, contains('tags: [esp]'));
    expect(find.text('ESP32-S3'), findsOneWidget); // back on the book, reloaded
  });

  testWidgets('details of another shelf type are read-only and kept', (t) async {
    final shelf = electronicsShelf();
    await shelf.writeText('ESP32/_book.md', '---\nhandbook: false\nchapters:\n  - Setup\ndetails:\n  MCU: X\n  Camera: OV2640\n---\n');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    expect(find.text('Other details'), findsOneWidget);
    expect(find.text('OV2640'), findsOneWidget);
    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();
    expect(find.text('OTHER DETAILS · READ-ONLY'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Y');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(await shelf.readText('ESP32/_book.md'), contains('Camera: OV2640'));
  });

  testWidgets('a broken _book.md opens the file-error window and is not changed', (t) async {
    final shelf = electronicsShelf();
    const broken = '---\nchapters: [oops\n---\n';
    await shelf.writeText('ESP32/_book.md', broken);
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    expect(find.text("This file can't be read"), findsOneWidget);
    expect(find.text('ESP32/_book.md'), findsOneWidget);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(await shelf.readText('ESP32/_book.md'), broken);
    expect(find.text('Shelf type · Board programming'), findsOneWidget); // back on the shelf
  });

  testWidgets('add a standard chapter from the shelf type', (t) async {
    final shelf = electronicsShelf();
    await shelf.writeText('ESP32/_book.md', '---\nhandbook: false\nchapters:\n  - Setup\n---\n');
    await shelf.delete('ESP32/First program.md');
    await shelf.delete('ESP32/Wi-Fi connection.md');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('Add a standard chapter'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.textContaining('Add a standard chapter'));
    await t.pumpAndSettle();
    expect(find.textContaining('From the shelf type · Board programming'), findsOneWidget);
    await t.tap(find.text('First program').last);
    await t.pumpAndSettle();
    expect(await shelf.exists('ESP32/First program.md'), true);
    expect(await shelf.readText('ESP32/_book.md'), contains('- First program'));
  });

  testWidgets('settings: text size is remembered, folder shown', (t) async {
    final (s, _) = await setup();
    await launch(t, s);
    await t.tap(find.byIcon(Icons.settings_outlined));
    await t.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    await t.tap(find.text('Large'));
    await t.pumpAndSettle();
    expect(s.settings.textSize, TextSize.large);
  });
}

/// Gallery and camera stand-in: hands out what a test queues.
class FakeMediaPicker implements MediaPicker {
  final List<PickedMedia> next = [];
  @override
  Future<List<PickedMedia>> gallery() async {
    final r = List<PickedMedia>.of(next);
    next.clear();
    return r;
  }

  @override
  Future<PickedMedia?> cameraPhoto() async => next.isEmpty ? null : next.removeAt(0);

  @override
  Future<PickedMedia?> cameraVideo() async => next.isEmpty ? null : next.removeAt(0);
}

class _NoGuideForTests implements GuideSource {
  const _NoGuideForTests();
  @override
  Future<FileMap> load() async => {};
}
