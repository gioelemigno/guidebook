import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/load_fonts.dart';
import 'browse_test.dart' as b;
import 'follow_golden_test.dart' show loadExample;

/// Screenshots of the shelf type screens at 390x844 like the design boards.
/// Regenerate with `./dev.sh test test/features/types_golden_test.dart --update-goldens`.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../goldens/$name.png'));
  }

  Future<void> tapText(WidgetTester t, String s) async {
    await t.tap(find.text(s));
    await t.pumpAndSettle();
  }

  testWidgets('shelf type screens', (t) async {
    final shelf = await loadExample('Electronic boards');
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    await tapText(t, 'Shelf types');
    await shot(t, 'types_list');
    await tapText(t, 'Board programming');
    await shot(t, 'type_editor');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await t.pumpAndSettle();
    await shot(t, 'type_editor_bottom');
    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await shot(t, 'type_field_edit');
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pumpAndSettle();
    await shot(t, 'type_field_delete');
    await tapText(t, 'Cancel');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).at(3));
    await t.pumpAndSettle();
    await shot(t, 'type_field_choice');
    await t.tap(find.byIcon(Icons.close_rounded).first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).at(5));
    await t.pumpAndSettle();
    await shot(t, 'type_chapter_edit');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Duplicate type'), 300, scrollable: find.byType(Scrollable).first);
    await tapText(t, 'Duplicate type');
    await shot(t, 'type_new_copy');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    // change something, then leave
    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), 'Microcontroller on the board');
    await tapText(t, 'Save');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    await shot(t, 'type_update_shelves');
    await tapText(t, 'Update');
    await tapText(t, 'Software');
    await shot(t, 'type_editor_software');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    await tapText(t, 'New shelf type');
    await shot(t, 'type_new_empty');
  });
}
