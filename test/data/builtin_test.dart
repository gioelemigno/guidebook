
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/browse_test.dart' show FakeFolders;
import '../helpers/disk_guide.dart';

void main() {
  late FakeFolders folders;
  late ShelfRegistry registry;
  late LibraryService library;
  late BuiltInGuide guide;
  MemoryStorage storageOf(String uri) => folders.shelves.putIfAbsent(uri, MemoryStorage.new);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    registry = ShelfRegistry(await SharedPreferences.getInstance());
    folders = FakeFolders({});
    library = LibraryService(
      access: folders,
      registry: registry,
      storageFor: (uri) => storageOf(uri),
      repositoryFor: (ref) => ShelfRepository(storageOf(ref.uri), progress: MemoryProgressStore(), shelfKey: ref.id),
    );
    guide = BuiltInGuide(source: DiskGuide(), library: library, registry: registry, storageFor: (u) => storageOf(u));
    await registry.setRoot('root', 'Guidebook');
  });

  test('first run copies the shelf once; it loads as a handbook with 4 chapters', () async {
    final ref = await guide.installFirstRun();
    expect(ref!.name, 'Application software');
    final repo = library.repositoryFor(ref);
    expect((await repo.loadType()).name, 'Software');
    final books = await repo.listBooks();
    expect(books.map((b) => (b.name, b.handbook)), [('Guidebook', true)]);
    final names = await repo.chapterNames('Guidebook');
    expect(names, ['Follow a guide', 'Write your own guide', 'Handbooks and links', 'Share a guide']);
    expect([for (final n in names) (await repo.loadChapter('Guidebook', n)).groups.length], [5, 5, 3, 2]);
    expect((await repo.loadBookMeta('Guidebook')).intro, startsWith('Guidebook keeps guides as Markdown files.'));
    // second start does nothing, and a deleted shelf is not copied again
    expect(await guide.installFirstRun(), isNull);
  });

  test('install never overwrites a folder that is already there', () async {
    await guide.install();
    final ref = guide.existing!;
    final storage = storageOf(ref.uri);
    await storage.writeText('Guidebook/Extra.md', 'mine');
    expect(await guide.install(), isNull);
    expect(await storage.exists('Guidebook/Extra.md'), isTrue);
  });

  test('restore gives the handbook as an importable package; a clash defaults to using the one here', () async {
    await guide.install();
    final ref = guide.existing!;
    final files = await guide.restoreFiles();
    expect(files.keys.every((k) => k.startsWith('Guidebook/')), isTrue);
    final importer = Importer(library.repositoryFor(ref));
    final plan = await importer.plan(files);
    expect(plan.clashes.single.name, 'Guidebook');
    expect(plan.clashes.single.defaultChoice, ClashChoice.useExisting);
  });
}
