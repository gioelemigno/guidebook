import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/app/media_picker.dart';
import 'package:guidebook/features/viewer/media_widgets.dart';
import 'dart:typed_data';

import '../helpers/load_fonts.dart';
import 'browse_test.dart' as b;
import 'follow_golden_test.dart' show loadExample;

/// Screenshots of the edit screens with the example shelf, at 390x844 like the
/// design boards. Regenerate with
/// `./dev.sh test test/features/edit_golden_test.dart --update-goldens`.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    videoControllerFactory = (_, _, _) async => throw StateError('no video player in tests');
  });

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../goldens/$name.png'));
  }

  testWidgets('edit screens', (t) async {
    final shelf = await loadExample('Electronic boards');
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Setup').first);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.edit_outlined).first);
    await t.pumpAndSettle();
    await shot(t, 'edit_chapter');

    await t.tap(find.text('2 · Choose one'));
    await t.pumpAndSettle();
    await shot(t, 'edit_step_ways');

    await t.tap(find.byKey(const Key('way-chip')));
    await t.pumpAndSettle();
    await shot(t, 'edit_step_type');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.text('2a.2 · Paste the Boards Manager URL'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('2a.2 · Paste the Boards Manager URL'));
    await t.pumpAndSettle();
    await shot(t, 'edit_substep');

    await t.tap(find.byIcon(Icons.link_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('target-Install Arduino IDE')));
    await t.pumpAndSettle();
    await shot(t, 'edit_picker');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();

    // large video dialog and delete dialog
    (s.media as b.FakeMediaPicker).next.add(PickedMedia(name: 'VID_20261119_182311.mp4', bytes: Uint8List(240 * 1024), isVideo: true, duration: const Duration(minutes: 3, seconds: 2), ext: 'mp4'));
    await t.tap(find.text('Gallery'));
    await t.pumpAndSettle();
    await shot(t, 'edit_video_large');
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await t.pumpAndSettle();
    await shot(t, 'edit_delete_substep');
  });
}
