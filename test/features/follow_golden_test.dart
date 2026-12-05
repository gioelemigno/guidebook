import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:guidebook/features/viewer/media_widgets.dart';

import '../helpers/load_fonts.dart';
import 'browse_test.dart' as b;

/// Screenshots of the follow screens with the example shelf (real photos), at
/// 390x844 like the design boards. Regenerate with
/// `./dev.sh test test/features/follow_golden_test.dart --update-goldens`.
Future<MemoryStorage> loadExample(String shelf) async {
  final root = Directory('examples/Guidebook/$shelf');
  final m = MemoryStorage();
  for (final f in root.listSync(recursive: true).whereType<File>()) {
    final rel = f.path.substring(root.path.length + 1);
    if (rel.endsWith('.mp4')) {
      await m.writeBytes(rel, Uint8List(1));
    } else {
      await m.writeBytes(rel, f.readAsBytesSync());
    }
  }
  return m;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    videoControllerFactory = (_, _, _) async => throw StateError('no video player in tests');
  });

  Future<void> shot(WidgetTester t, String name) async {
    // photos decode on another thread: give them a moment
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../goldens/$name.png'));
  }

  testWidgets('follow screens', (t) async {
    final shelf = await loadExample('Electronic boards');
    final (s, _) = await b.setup(shelves: {'root/Electronic boards': shelf});
    await b.launch(t, s);
    const key = 'root/Electronic boards';
    await s.progress.setDone(key, 'ESP32', 'Setup', '1', true);
    await s.progress.setDone(key, 'ESP32', 'Setup', '2a.1', true);
    await s.progress.setChosenWay(key, 'ESP32', 'Setup', 2, 'a');

    await t.tap(find.text('Electronic boards'));
    await t.pumpAndSettle();
    await t.tap(find.text('ESP32').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Setup').first);
    await t.pumpAndSettle();
    await shot(t, 'chapter');

    // step 1: a photo, text with a link, References
    await t.tap(find.text('1 · Install the Arduino IDE'));
    await t.pumpAndSettle();
    await shot(t, 'viewer');
    await t.tap(find.textContaining('References ·'));
    await t.pumpAndSettle();
    await shot(t, 'references');
    await t.tapAt(const Offset(195, 60));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();

    // substep with a code block, then "Switch" -> choose one
    await t.tap(find.textContaining('2a.2 ·'));
    await t.pumpAndSettle();
    await shot(t, 'viewer_code');
    await t.tap(find.text('Switch'));
    await t.pumpAndSettle();
    await shot(t, 'choice');
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();

    await t.tap(find.text('Install Arduino IDE'));
    await t.pumpAndSettle();
    await t.tap(find.text('Windows').last);
    await t.pumpAndSettle();
    await shot(t, 'handbook_chapter');
  });
}
