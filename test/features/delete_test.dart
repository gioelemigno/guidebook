import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show launch, setup;
import 'create_test.dart' show tapIcon, tapText;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('Delete a book: confirm, then it is gone with its progress', (t) async {
    final shelf = electronicsShelf();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await s.progress.setDone('root/Electronic boards', 'ESP32', 'Setup', '1', true);
    await launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'ESP32');
    await tapIcon(t, Icons.delete_outline_rounded);
    expect(find.text('Delete ESP32?'), findsOneWidget);
    await tapText(t, 'Cancel');
    expect(await shelf.exists('ESP32/_book.md'), isTrue);
    await tapIcon(t, Icons.delete_outline_rounded);
    await tapText(t, 'Delete');
    expect(await shelf.exists('ESP32'), isFalse);
    expect(find.text('Shelf type · Board programming'), findsOneWidget); // back on the shelf
    expect(await s.progress.doneLabels('root/Electronic boards', 'ESP32', 'Setup'), isEmpty);
  });

  testWidgets('Delete a handbook says how many steps link to it', (t) async {
    final shelf = electronicsShelf();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await launch(t, s);
    await tapText(t, 'Electronic boards');
    await tapText(t, 'Install Arduino IDE');
    await tapIcon(t, Icons.delete_outline_rounded);
    expect(find.textContaining('1 step links to it'), findsOneWidget);
    await tapText(t, 'Delete');
    expect(await shelf.exists('Install Arduino IDE'), isFalse);
  });

  testWidgets('Delete a shelf: folder and registry entry go, the Library shows the rest', (t) async {
    final (s, f) = await setup();
    await launch(t, s);
    await tapText(t, 'Watches');
    await tapIcon(t, Icons.delete_outline_rounded);
    expect(find.text('Delete Watches?'), findsOneWidget);
    expect(find.textContaining('1 book and 1 handbook'), findsNothing); // fixture has 1 book only
    await tapText(t, 'Delete');
    expect(find.text('Watches'), findsNothing);
    expect(f.shelves.containsKey('root/Watches'), isFalse);
    expect(s.registry.shelves.any((r) => r.name == 'Watches'), isFalse);
    expect(find.text('Electronic boards'), findsOneWidget);
  });
}
