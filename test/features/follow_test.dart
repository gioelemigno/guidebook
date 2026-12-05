import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/services.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:guidebook/features/viewer/media_widgets.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';
import 'browse_test.dart' show launch, setup;

Future<Map<String, String>> snapshot(MemoryStorage s) async => {
      for (final f in await s.listFilesRecursive('')) f: await s.readText(f),
    };

Future<void> openSetup(WidgetTester t, AppServices s) async {
  await launch(t, s);
  await t.tap(find.text('Electronic boards'));
  await t.pumpAndSettle();
  await t.tap(find.text('ESP32').first);
  await t.pumpAndSettle();
  await t.tap(find.text('Setup').first);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    videoControllerFactory = (_, _, _) async => throw StateError('no video player in tests');
  });

  testWidgets('reset progress: greyed when nothing is done; clears done marks after confirming', (t) async {
    final shelf = electronicsShelf();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await openSetup(t, s);
    expect(find.text('0 of 3 steps'), findsOneWidget);
    // nothing to reset: the button does nothing
    await t.tap(find.byIcon(Icons.restart_alt_rounded));
    await t.pumpAndSettle();
    expect(find.text('Reset progress?'), findsNothing);

    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    await t.tap(find.text('Done, next step'));
    await t.pumpAndSettle();
    while (find.byIcon(Icons.restart_alt_rounded).evaluate().isEmpty) {
      await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await t.pumpAndSettle();
    }
    expect(find.text('1 of 3 steps'), findsOneWidget);

    await t.tap(find.byIcon(Icons.restart_alt_rounded));
    await t.pumpAndSettle();
    expect(find.text('Reset progress?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('1 of 3 steps'), findsOneWidget);
    await t.tap(find.byIcon(Icons.restart_alt_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset'));
    await t.pumpAndSettle();
    expect(find.text('0 of 3 steps'), findsOneWidget);
  });

  testWidgets('follow a chapter from step 1 to step 3, with ways; nothing is written to the shelf', (t) async {
    final shelf = electronicsShelf();
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    final before = await snapshot(shelf); // after the test helper wrote its type file
    await openSetup(t, s);

    // Chapter board
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('0 of 3 steps'), findsOneWidget);
    expect(find.text('Start at step 1'), findsOneWidget);
    expect(find.text('STEP 2 · CHOOSE ONE'), findsOneWidget);
    expect(find.text('2a · Use the Boards Manager'), findsOneWidget);

    // step 1 (no substeps): one screen, then "choose one" comes up
    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    expect(find.text('Step 1'), findsOneWidget);
    expect(find.text('References · 1'), findsOneWidget);
    await t.tap(find.text('Done, next step'));
    await t.pumpAndSettle();
    expect(find.text('Step 2 · Choose one'), findsOneWidget);
    expect(find.text('Two ways to reach the same result. Then you continue at step 3.'), findsOneWidget);
    expect(find.text('Start 2a'), findsOneWidget);

    // pick 2b, change my mind to 2a
    await t.tap(find.text('Install the package by hand'));
    await t.pumpAndSettle();
    expect(find.text('Start 2b'), findsOneWidget);
    await t.tap(find.text('Use the Boards Manager'));
    await t.pumpAndSettle();
    await t.tap(find.text('Start 2a'));
    await t.pumpAndSettle();

    // 2a: substep 1 of 3 (its own screen is skipped until the reader goes back)
    expect(find.text('Step 2a · substep 1 of 3'), findsOneWidget);
    expect(find.text('Way 1 of 2 · '), findsOneWidget);
    await t.tap(find.text('Done, next substep'));
    await t.pumpAndSettle();
    expect(find.text('Step 2a · substep 2 of 3'), findsOneWidget);
    expect(find.text('Paste the Boards Manager URL'), findsOneWidget);
    await t.tap(find.text('Done, next substep'));
    await t.pumpAndSettle();
    expect(find.text('Step 2a · substep 3 of 3'), findsOneWidget);
    await t.tap(find.text('Done, next step'));
    await t.pumpAndSettle();
    expect(find.text('Step 3 · substep 1 of 2'), findsOneWidget);

    // leave: the chapter shows 2 of 3 and carries on at 3
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    expect(find.text('2 of 3 steps'), findsOneWidget);
    expect(find.text('Continue at step 3'), findsOneWidget);
    expect(find.textContaining('Skipped'), findsOneWidget);
    expect(find.textContaining('chosen'), findsOneWidget);
    expect(find.text('3.1 · Choose "ESP32 Dev Module"'), findsOneWidget);

    // marks are on the phone, not in the folder
    final key = AppScope.of(t.element(find.byType(Scaffold).first)).registry.shelves.first.id;
    final marks = await s.progress.doneLabels(key, 'ESP32', 'Setup');
    expect(marks, {'1', '2a.1', '2a.2', '2a.3', '2a'});
    expect(await s.progress.chosenWays(key, 'ESP32', 'Setup'), {2: 'a'});
    expect(await snapshot(shelf), before);
  });

  testWidgets('References sheet and a handbook reached from a step', (t) async {
    final (s, _) = await setup();
    await openSetup(t, s);
    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    await t.tap(find.text('References · 1'));
    await t.pumpAndSettle();
    expect(find.text('References'), findsOneWidget);
    expect(find.text('HANDBOOK'), findsOneWidget);
    expect(find.text('Electronic boards · 3 chapters'), findsOneWidget);
    await t.tap(find.text('Install Arduino IDE').last);
    await t.pumpAndSettle();
    expect(find.text('Back to ESP32, Setup 1'), findsOneWidget);
    expect(find.text('Handbook'), findsOneWidget);
    await t.tap(find.text('Back to ESP32, Setup 1'));
    await t.pumpAndSettle();
    expect(find.text('Step 1'), findsOneWidget);
  });

  testWidgets('a link that cannot be found is listed as missing and does not open', (t) async {
    final shelf = electronicsShelf();
    await shelf.writeText('ESP32/Setup.md', '## 1 Install\nSee [Old](../Install%20Old%20IDE/_book.md).\n');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await openSetup(t, s);
    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    await t.tap(find.text('References · 1'));
    await t.pumpAndSettle();
    expect(find.text('MISSING'), findsOneWidget);
    expect(find.text('Not found in this bookshelf. Fix the link in the comment.'), findsOneWidget);
    await t.tap(find.text('Install Old IDE'));
    await t.pumpAndSettle();
    expect(find.text('That link cannot be found in this bookshelf.'), findsOneWidget);
  });

  testWidgets('a handbook chapter lists its steps; a step opens in the viewer', (t) async {
    final (s, _) = await setup();
    await launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('Install Arduino IDE'));
    await t.pumpAndSettle();
    await t.tap(find.text('Windows'));
    await t.pumpAndSettle();
    expect(find.text('Handbook chapter'), findsOneWidget);
    expect(find.text('1 · Download'), findsOneWidget);
    await t.tap(find.text('1 · Download'));
    await t.pumpAndSettle();
    expect(find.text('Step 1'), findsOneWidget);
    expect(find.text('Get it.'), findsOneWidget);
  });

  testWidgets('code blocks have a copy button', (t) async {
    final shelf = electronicsShelf();
    await shelf.writeText('ESP32/Setup.md', '## 1 Install\nRun:\n\n```\nidf.py build\n```\n');
    final (s, _) = await setup(shelves: {'root/Electronic boards': shelf});
    await openSetup(t, s);
    await t.tap(find.text('Start at step 1'));
    await t.pumpAndSettle();
    expect(find.text('idf.py build'), findsOneWidget);
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    await t.tap(find.byIcon(Icons.copy_rounded));
    await t.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });
}
