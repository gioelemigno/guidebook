import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/progress/drift_progress_store.dart';
import 'package:guidebook/data/progress/progress_database.dart';
import 'package:guidebook/data/progress/progress_store.dart';

/// The same behaviour must hold for the in-memory and the SQLite store.
void main() {
  final makers = <String, (ProgressStore, Future<void> Function())Function()>{
    'memory': () => (MemoryProgressStore(), () async {}),
    'sqlite (drift)': () {
      final db = ProgressDatabase(NativeDatabase.memory());
      return (DriftProgressStore(db), db.close);
    },
  };

  makers.forEach((name, make) {
    group(name, () {
      late ProgressStore p;
      late Future<void> Function() close;
      setUp(() => (p, close) = make());
      tearDown(() => close());

      test('mark and unmark', () async {
        await p.setDone('s', 'ESP32', 'Setup', '2a.1', true);
        await p.setDone('s', 'ESP32', 'Setup', '2a.1', true); // idempotent
        expect(await p.isDone('s', 'ESP32', 'Setup', '2a.1'), true);
        expect(await p.isDone('other', 'ESP32', 'Setup', '2a.1'), false);
        await p.setDone('s', 'ESP32', 'Setup', '2a.1', false);
        expect(await p.doneLabels('s', 'ESP32', 'Setup'), isEmpty);
      });

      test('renames move marks', () async {
        await p.setDone('s', 'B', 'C', '1', true);
        await p.renameChapter('s', 'B', 'C', 'D');
        expect(await p.doneLabels('s', 'B', 'D'), {'1'});
        await p.renameBook('s', 'B', 'E');
        expect(await p.doneLabels('s', 'E', 'D'), {'1'});
        expect(await p.doneLabels('s', 'B', 'D'), isEmpty);
      });

      test('swapping labels does not collide', () async {
        await p.setDone('s', 'B', 'C', '2', true);
        await p.setDone('s', 'B', 'C', '3', true);
        await p.setDone('s', 'B', 'C', '4', true);
        await p.remapLabels('s', 'B', 'C', {'2': '3', '3': '2'}, {'4'});
        expect(await p.doneLabels('s', 'B', 'C'), {'2', '3'});
      });

      test('chosen ways are kept per chapter and follow renames and renumbering', () async {
        await p.setChosenWay('s', 'B', 'C', 2, 'a');
        await p.setChosenWay('s', 'B', 'C', 2, 'b'); // choosing again replaces
        await p.setChosenWay('s', 'B', 'C', 5, 'a');
        expect(await p.chosenWays('s', 'B', 'C'), {2: 'b', 5: 'a'});
        expect(await p.chosenWays('s', 'B', 'Other'), isEmpty);

        await p.renameChapter('s', 'B', 'C', 'D');
        expect(await p.chosenWays('s', 'B', 'D'), {2: 'b', 5: 'a'});
        expect(await p.chosenWays('s', 'B', 'C'), isEmpty);

        // a step inserted before: 2b -> 3b, 5a is removed
        await p.remapLabels('s', 'B', 'D', {'2b': '3b'}, {'5a'});
        expect(await p.chosenWays('s', 'B', 'D'), {3: 'b'});

        await p.retainOnly('s', 'B', 'D', {'1'});
        expect(await p.chosenWays('s', 'B', 'D'), isEmpty);

        await p.setChosenWay('s', 'B', 'D', 2, 'a');
        await p.renameBook('s', 'B', 'E');
        expect(await p.chosenWays('s', 'E', 'D'), {2: 'a'});
        await p.deleteBook('s', 'E');
        expect(await p.chosenWays('s', 'E', 'D'), isEmpty);
      });

      test('retain and delete', () async {
        for (final l in ['1', '2', '9']) {
          await p.setDone('s', 'B', 'C', l, true);
        }
        await p.setDone('s', 'B', 'X', '1', true);
        await p.retainOnly('s', 'B', 'C', {'1', '2'});
        expect(await p.doneLabels('s', 'B', 'C'), {'1', '2'});
        await p.deleteChapter('s', 'B', 'C');
        expect(await p.doneLabels('s', 'B', 'X'), {'1'});
        await p.deleteBook('s', 'B');
        await p.setDone('s2', 'B', 'X', '1', true);
        await p.deleteShelf('s2');
        expect(await p.doneLabels('s2', 'B', 'X'), isEmpty);
      });
    });
  });

  test('sqlite file: marks and chosen ways survive closing the app', () async {
    final dir = Directory.systemTemp.createTempSync('gb_progress');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/progress.sqlite');
    var db = ProgressDatabase(NativeDatabase(file));
    var p = DriftProgressStore(db);
    await p.setDone('s', 'B', 'C', '2a.1', true);
    await p.setChosenWay('s', 'B', 'C', 2, 'a');
    await db.close();

    db = ProgressDatabase(NativeDatabase(file));
    p = DriftProgressStore(db);
    expect(await p.doneLabels('s', 'B', 'C'), {'2a.1'});
    expect(await p.chosenWays('s', 'B', 'C'), {2: 'a'});
    await db.close();
  });
}
