import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';

import '../helpers/disk_guide.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show launch, setup;
import 'create_test.dart' show tapText;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('A fresh install shows the built-in shelf with its handbook', (t) async {
    final (s, _) = await setup(shelves: {}, guide: DiskGuide());
    await launch(t, s);
    expect(find.text('Application software'), findsOneWidget);
    await tapText(t, 'Application software');
    expect(find.text('Shelf type · Software'), findsOneWidget);
    expect(find.text('Guidebook'), findsOneWidget);
    await tapText(t, 'Guidebook');
    expect(find.text('Follow a guide'), findsWidgets);
    expect(find.text('4'), findsWidgets);
    expect(find.textContaining('5 steps'), findsNWidgets(2));
  });

  testWidgets('Without a bookshelves folder the first run asks for one, then copies the shelf', (t) async {
    final (s, f) = await setup(shelves: {}, guide: DiskGuide(), root: false);
    f.nextPick = const PickedFolder(uri: 'root', name: 'Guidebook');
    await launch(t, s);
    expect(find.text('Choose where your bookshelves live'), findsOneWidget);
    await tapText(t, 'OK');
    expect(find.text('Application software'), findsOneWidget);
    expect(s.registry.builtInDone, isTrue);
  });

  testWidgets('Cancelling the first-run folder leaves the empty Library; Restore brings the shelf', (t) async {
    final (s, f) = await setup(shelves: {}, guide: DiskGuide(), root: false);
    await launch(t, s);
    await tapText(t, 'OK');
    expect(find.text('No bookshelves yet'), findsOneWidget);
    f.nextPick = const PickedFolder(uri: 'root', name: 'Guidebook');
    await tapText(t, 'Restore the Guidebook guide');
    await tapText(t, 'OK');
    expect(find.text('Shelf type · Software'), findsOneWidget);
    expect(find.text('Guidebook'), findsOneWidget);
  });

  testWidgets('Restore with the shelf still there: the handbook clashes, and comes back quietly when deleted', (t) async {
    final (s, _) = await setup(shelves: {}, guide: DiskGuide());
    await launch(t, s);
    final files = await s.builtIn.restoreFiles();
    final plan = await s.importer(s.builtIn.existing!).plan(files);
    expect(plan.clashes.single.name, 'Guidebook');
    // deleting the handbook and restoring again brings it back without a question
    await s.repository(s.builtIn.existing!).deleteBook('Guidebook');
    final plan2 = await s.importer(s.builtIn.existing!).plan(files);
    expect(plan2.clashes, isEmpty);
  });
}
