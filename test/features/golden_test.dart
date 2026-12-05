import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/load_fonts.dart';
import 'browse_test.dart' as b;

/// Screenshots of the browse screens at 390x844 (the size of the design
/// boards), kept in test/goldens/ so a change in the look shows up as a diff.
/// Regenerate with `./dev.sh test test/features/golden_test.dart --update-goldens`
/// and compare with the PNGs in the design hand-off (`screens/`).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> shot(WidgetTester t, String name) =>
      expectLater(find.byType(MaterialApp), matchesGoldenFile('../goldens/$name.png'));

  testWidgets('browse screens', (t) async {
    final (s, _) = await b.setup();
    await b.launch(t, s);
    await shot(t, 'library');

    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await shot(t, 'shelf');

    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    await shot(t, 'book');

    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();
    await shot(t, 'book_details_edit');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();

    await t.tap(find.text('Install Arduino IDE'));
    await t.pumpAndSettle();
    await shot(t, 'handbook');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();

    await t.tap(find.byIcon(Icons.settings_outlined));
    await t.pumpAndSettle();
    await shot(t, 'settings');
  });
}
