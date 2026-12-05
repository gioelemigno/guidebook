import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/format/book_codec.dart';
import 'package:guidebook/data/format/chapter_codec.dart';
import 'package:guidebook/data/format/chapter_ops.dart';
import 'package:guidebook/data/format/format_problem.dart';
import 'package:guidebook/data/format/links.dart';
import 'package:guidebook/data/format/names.dart';
import 'package:guidebook/data/format/type_codec.dart';
import 'package:guidebook/data/model/model.dart';

import 'fixtures.dart';

void main() {
  group('chapter codec (ESP32 with ways 2a/2b)', () {
    final c = ChapterCodec.parse(esp32Setup);

    test('reads steps, ways, substeps and media', () {
      expect(c.intro, 'Optional introduction.');
      expect(c.steps.map((s) => s.label), ['1', '2a', '2b', '3']);
      expect(c.groups.length, 3);
      final s2a = c.steps[1];
      expect(s2a.title, 'Use the Boards Manager');
      expect(s2a.media.map((m) => m.path), ['media/img-0002.jpg', 'media/vid-0001.mp4']);
      expect(s2a.media[1].isVideo, true);
      expect(s2a.comment, 'Add the ESP32 URL to the board manager.');
      expect(s2a.substeps.map((u) => s2a.substepLabel(u)), ['2a.1', '2a.2', '2a.3']);
      expect(s2a.substeps[1].media.single.path, 'media/img-0003.jpg');
      expect(s2a.substeps[1].comment, 'Paste the URL and press OK.');
      expect(c.steps[3].substeps[0].title, 'Choose "ESP32 Dev Module"');
    });

    test('writes the canonical text back unchanged', () {
      expect(ChapterCodec.write(c), esp32Setup);
    });

    test('keeps what it does not understand', () {
      const text = '''## 1 Start
Text.
## Extra notes
Kept as text of step 1.
#### deep heading
> [!note] callout
```md
## 2 not a heading, inside code
### 2.1 neither
```
### 1.1 Sub
More.
''';
      final p = ChapterCodec.parse(text);
      expect(p.steps.length, 1);
      expect(p.steps[0].comment, contains('## Extra notes'));
      expect(p.steps[0].comment, contains('#### deep heading'));
      expect(p.steps[0].comment, contains('## 2 not a heading, inside code'));
      expect(p.steps[0].substeps.single.comment, 'More.');
      expect(ChapterCodec.write(p), text);
    });

    test('normalises line endings and blank lines only', () {
      final p = ChapterCodec.parse('## 1 A\r\n\r\n\r\ntext\r\n\r\n\r\n## 2 B\r\n');
      expect(ChapterCodec.write(p), '## 1 A\ntext\n\n## 2 B\n');
    });
  });

  group('step fields', () {
    const text = '''## 1 Fit the spring
![](media/img-0001.jpg)

| Field | Value |
|---|---|
| Torque | 1.2 |
| Part | A\\|B |

Comment text.
### 1.1 Check
| Field | Value |
|---|---|
| Part | C |
''';

    test('table after the media and before the comment round-trips', () {
      final c = ChapterCodec.parse(text);
      final s1 = c.steps.single;
      expect(s1.media.single.path, 'media/img-0001.jpg');
      expect(s1.fields, {'Torque': '1.2', 'Part': 'A|B'});
      expect(s1.comment, 'Comment text.');
      expect(s1.substeps.single.fields, {'Part': 'C'});
      expect(ChapterCodec.write(c), text);
    });

    test('no fields, no table', () {
      expect(ChapterCodec.write(ChapterCodec.parse('## 1 A\nText.\n')), isNot(contains('| Field')));
    });

    test('type.yaml step_fields round trip and applies to chapters', () {
      const t = ShelfType(name: 'W', stepFields: [
        StepFieldDef(name: 'Torque', type: FieldType.number, unit: 'N·m', chapters: ['Assembly']),
        StepFieldDef(name: 'Part'),
        StepFieldDef(name: 'Tool', type: FieldType.choice, options: ['Screwdriver', 'Tweezers']),
      ]);
      expect(TypeCodec.parse(TypeCodec.write(t), file: 't'), t);
      expect(t.stepFieldsFor('Assembly').map((f) => f.name), ['Torque', 'Part', 'Tool']);
      expect(t.stepFieldsFor('Other').map((f) => f.name), ['Part', 'Tool']);
    });
  });

  group('book codec (_book.md)', () {
    test('reads the FORMAT.md example', () {
      final m = BookCodec.parse(esp32Book, file: 'ESP32/_book.md');
      expect(m.handbook, false);
      expect(m.chapters, ['Setup', 'First program', 'Wi-Fi connection']);
      expect(m.cover, 'media/cover.jpg');
      expect(m.details, {'MCU': 'ESP32-WROOM-32', 'Clock': '240 MHz', 'Flash': '4 MB'});
    });

    test('round-trips the example', () {
      final m = BookCodec.parse(esp32Book, file: 'f');
      final out = BookCodec.write(m, existing: esp32Book, file: 'f');
      // the front matter is byte for byte the same; the chapter list is added below it
      expect(out, startsWith(esp32Book));
      expect(out.substring(esp32Book.length), '## Chapters\n\n1. [Setup](Setup.md)\n2. [First program](First%20program.md)\n3. [Wi-Fi connection](Wi-Fi%20connection.md)\n');
      expect(BookCodec.write(BookCodec.parse(out, file: 'f'), existing: out, file: 'f'), out);
    });

    test('a handbook is flagged and a missing flag reads as false', () {
      expect(BookCodec.parse(handbookBook, file: 'f').handbook, true);
      expect(BookCodec.parse('---\nchapters: []\n---\n', file: 'f').handbook, false);
      expect(BookCodec.parse('no front matter', file: 'f').chapters, isEmpty);
    });

    test('keeps unknown keys and the text below', () {
      const src = '---\ntags: [a, b]\nhandbook: false\n# comment\nchapters:\n- Setup\n---\nNotes below.\n';
      final m = BookCodec.parse(src, file: 'f');
      final out = BookCodec.write(m.copyWith(chapters: ['Setup', 'Two']), existing: src, file: 'f');
      expect(out, contains('tags: [a, b]'));
      expect(out, contains('# comment'));
      expect(out, contains('---\nNotes below.\n\n## Chapters\n\n1. [Setup](Setup.md)\n2. [Two](Two.md)\n'));
      expect(BookCodec.parse(out, file: 'f').chapters, ['Setup', 'Two']);
    });

    test('numbers keep the text as typed (watch ETA 2824-2)', () {
      final m = BookCodec.parse(
          '---\ndetails:\n  Jewels: 25\n  Amplitude: 1.50\n---\n', file: 'f');
      expect(m.details, {'Jewels': '25', 'Amplitude': '1.50'});
      final out = BookCodec.write(m, existing: null, file: 'f');
      expect(out, contains('Jewels: 25'));
      expect(out, contains('Amplitude: 1.50'));
    });

    test('a broken front matter reports file and line', () {
      expect(
          () => BookCodec.parse('---\nchapters: [unclosed\n---\n', file: 'ESP32/_book.md'),
          throwsA(isA<FormatProblem>().having((e) => e.file, 'file', 'ESP32/_book.md').having((e) => e.line, 'line', isNotNull)));
      expect(() => BookCodec.parse('---\nhandbook: false\n', file: 'f'), throwsA(isA<FormatProblem>()));
    });
  });

  group('type codec (type.yaml)', () {
    test('reads and rewrites the FORMAT.md example identically', () {
      final t = TypeCodec.parse(boardType, file: 't');
      expect(t.name, 'Board programming');
      expect(t.fields[1].type, FieldType.choice);
      expect(t.fields[1].options, ['3.3 V', '5 V']);
      expect(t.chapters.map((c) => c.name), ['Setup', 'First program']);
      expect(TypeCodec.write(t), boardType);
    });

    test('rejects an unknown field type and bad yaml', () {
      expect(() => TypeCodec.parse('name: X\nfields:\n  - name: A\n    type: color\n', file: 't'),
          throwsA(isA<FormatProblem>()));
      expect(() => TypeCodec.parse('name: [', file: 't'), throwsA(isA<FormatProblem>()));
    });

    test('quotes names that would break yaml', () {
      const t = ShelfType(name: 'Wi-Fi: "fast"', fields: [FieldDef(name: '2824', type: FieldType.choice, options: ['a, b', '5'])]);
      expect(TypeCodec.parse(TypeCodec.write(t), file: 't'), t);
    });
  });

  group('names', () {
    test('forbidden characters, dot, length, duplicates', () {
      expect(Names.validate('ESP32'), isNull);
      expect(Names.validate("Wi-Fi (2) & co's, v1.0+"), isNull);
      expect(Names.validate('a/b?')!.message, "These characters can't be used: / ?");
      expect(Names.validate('.hidden')!.kind, NameProblemKind.leadingDot);
      expect(Names.validate('x' * 81)!.kind, NameProblemKind.tooLong);
      expect(Names.validate('esp32', existing: ['ESP32'])!.message, 'Already used');
      expect(Names.validate('ESP32', existing: ['ESP32'], except: 'ESP32'), isNull);
      expect(Names.validate('  ')!.kind, NameProblemKind.empty);
    });

    test('unique name for "Keep both"', () {
      expect(Names.uniqueName('ESP32', ['ESP32']), 'ESP32 (2)');
      expect(Names.uniqueName('ESP32', ['ESP32', 'esp32 (2)']), 'ESP32 (3)');
      expect(Names.uniqueName('New', ['ESP32']), 'New');
    });
  });

  group('links', () {
    test('scan ignores images, code and external links', () {
      final l = LinkScanner.scan('''[a](x.md) ![img](media/a.jpg) `[no](c.md)` [web](https://x.org)
```
[no](d.md)
```
[b](../Install%20Arduino%20IDE/_book.md) [c](Setup.md#3%20Select%20the%20board)''');
      expect(l.map((e) => e.raw), ['x.md', 'https://x.org', '../Install%20Arduino%20IDE/_book.md', 'Setup.md#3%20Select%20the%20board']);
      expect(l[1].isExternal, true);
      expect(l[3].anchor, '3 Select the board');
      expect(l[2].pathPart, '../Install Arduino IDE/_book.md');
    });

    test('rewrite follows a renamed handbook', () {
      final out = LinkScanner.rewrite(
        'See [IDE](../Install%20Arduino%20IDE/_book.md).',
        fromFileOld: 'ESP32/Setup.md',
        fromFileNew: 'ESP32/Setup.md',
        retarget: (p, a) => p.startsWith('Install Arduino IDE/')
            ? ('Arduino (2)/${p.substring(20)}', a)
            : null,
      );
      expect(out, 'See [IDE](../Arduino%20%282%29/_book.md).');
    });

    test('rewrite leaves unrelated links byte for byte', () {
      const t = 'a [x](Setup.md) b [y](https://e.org) c';
      expect(LinkScanner.rewrite(t, fromFileOld: 'B/a.md', fromFileNew: 'B/a.md', retarget: (p, a) => null), t);
    });
  });

  group('chapter operations (renumbering)', () {
    test('add, delete and move renumber and trace headings', () {
      final c = ChapterCodec.parse(esp32Setup);
      final added = ChapterOps.addStep(c, afterGroup: 0, title: 'New');
      expect(added.steps.map((s) => s.label), ['1', '2', '3a', '3b', '4']);
      final edit = ChapterOps.diff(c, added);
      expect(edit.headingMap['3 Select the board and port'], '4 Select the board and port');
      expect(edit.labelMap['2a.1'], '3a.1');
      expect(edit.labelMap.containsKey('1'), false);

      final removed = ChapterOps.removeGroup(c, 1);
      expect(removed.steps.map((s) => s.label), ['1', '2']);
      final moved = ChapterOps.moveGroup(c, 2, 0);
      expect(moved.steps.map((s) => s.heading).first, '1 Select the board and port');
      expect(moved.steps.map((s) => s.label), ['1', '2', '3a', '3b']);
    });

    test('single step to ways and back', () {
      final c = ChapterCodec.parse('## 1 A\n## 2 B\n');
      final ways = ChapterOps.addWay(c, c.steps[1].id);
      expect(ways.steps.map((s) => s.label), ['1', '2a', '2b']);
      final back = ChapterOps.removeStep(ways, ways.steps[2].id);
      expect(back.steps.map((s) => s.label), ['1', '2a']); // a way can be alone
    });

    test('substeps renumber', () {
      final c = ChapterCodec.parse(esp32Setup);
      final s = c.steps[1];
      final r = ChapterOps.removeSubstep(c, s.substeps[0].id);
      expect(r.steps[1].substeps.map((u) => r.steps[1].substepLabel(u)), ['2a.1', '2a.2']);
      expect(r.steps[1].substeps[0].title, 'Paste the Boards Manager URL');
    });
  });
}
