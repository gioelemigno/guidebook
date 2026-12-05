import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/core/theme/app_theme.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/storage/memory_storage.dart';
import 'package:guidebook/features/edit/drawing/annotate_screen.dart';
import 'package:guidebook/features/edit/drawing/strokes.dart';

import '../data/fixtures.dart';
import '../helpers/load_fonts.dart';

Future<Uint8List> png(int w, int h) async {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFF445566));
  final img = await rec.endRecording().toImage(w, h);
  return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('draw, save: the picture is replaced, original and strokes stay private; erase all restores', (t) async {
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final original = (await t.runAsync(() => png(120, 80)))!;
    final shelf = MemoryStorage.withFiles({'ESP32/_book.md': esp32Book});
    await shelf.writeBytes('ESP32/media/img-0001.jpg', original);
    final drawings = MemoryDrawingStore();
    final repo = ShelfRepository(shelf, progress: MemoryProgressStore(), shelfKey: 'shelf', drawings: drawings);

    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, theme: buildTheme(), home: const Scaffold()));
    Future<void> open() async {
      unawaited(nav.currentState!.push(MaterialPageRoute<bool>(
        builder: (_) => AnnotateScreen(repo: repo, book: 'ESP32', media: const MediaRef('media/img-0001.jpg')),
      )));
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text('Draw on image'), findsOneWidget);
    for (final tool in ['Pen', 'Arrow', 'Circle', 'Box', 'Text', 'Erase']) {
      expect(find.text(tool), findsOneWidget);
    }
    // two strokes: a pen line and an arrow
    await t.drag(find.byKey(const Key('draw-canvas')), const Offset(60, 20));
    await t.tap(find.byKey(const Key('tool-arrow')));
    await t.pump();
    await t.drag(find.byKey(const Key('draw-canvas')), const Offset(-40, 30));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pumpAndSettle();

    final saved = await shelf.readBytes('ESP32/media/img-0001.jpg');
    expect(saved.sublist(0, 2), [0xFF, 0xD8]); // a JPEG now, the drawn picture
    expect(await drawings.original('shelf', 'ESP32', 'media/img-0001.jpg'), original);
    expect(strokesFromJson(await drawings.strokes('shelf', 'ESP32', 'media/img-0001.jpg')).map((s) => s.tool), [DrawTool.pen, DrawTool.arrow]);
    for (final f in await shelf.listFilesRecursive('')) {
      expect(f.contains('stroke') || f.endsWith('.orig'), isFalse, reason: 'private files must not be in the shelf: $f');
    }

    // edit again: the original with the strokes opens; undo both, save: the original is back
    await open();
    await t.tap(find.byIcon(Icons.undo_rounded));
    await t.pump();
    await t.tap(find.byIcon(Icons.undo_rounded));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pumpAndSettle();
    expect(await shelf.readBytes('ESP32/media/img-0001.jpg'), original);
    expect(await drawings.original('shelf', 'ESP32', 'media/img-0001.jpg'), isNull);
  });
}
