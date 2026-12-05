import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/format/chapter_codec.dart';
import 'package:guidebook/features/common/markdown_view.dart';

import 'fixtures.dart';

void main() {
  final chapter = ChapterCodec.parse(esp32Setup);

  group('ChapterFollow', () {
    test('groups: ways are one step, nothing chosen yet', () {
      final f = ChapterFollow(chapter, {}, {});
      expect(f.total, 3);
      expect(f.groups[1].hasWays, true);
      expect(f.groups[1].active, isNull);
      expect(f.nextUp, 0);
      expect(f.doneCount, 0);
    });

    test('a way group is done through the chosen way only', () {
      final f = ChapterFollow(chapter, {'1', '2a'}, {2: 'a'});
      expect(f.groups[1].active!.label, '2a');
      expect(f.doneCount, 2);
      expect(f.nextUp, 2);
      // the same marks without a choice do not complete the group
      expect(ChapterFollow(chapter, {'1', '2a'}, {}).doneCount, 1);
      // the other way chosen: 2b is not done
      expect(ChapterFollow(chapter, {'1', '2a'}, {2: 'b'}).doneCount, 1);
    });

    test('a step with substeps is done when all its substeps are', () {
      final f = ChapterFollow(chapter, {'3.1', '3.2'}, {});
      expect(f.isStepDone(chapter.steps.last), true);
      expect(ChapterFollow(chapter, {'3.1'}, {}).isStepDone(chapter.steps.last), false);
    });

    test('everything done: nextUp is null', () {
      final f = ChapterFollow(chapter, {'1', '2b', '3'}, {2: 'b'});
      expect(f.nextUp, isNull);
    });

    test('pages: own page only when the step has its own media or text', () {
      final s2a = chapter.steps[1];
      expect(s2a.label, '2a');
      expect(ChapterFollow.pages(s2a).map((p) => p.label), ['2a', '2a.1', '2a.2', '2a.3']);
      final s3 = chapter.steps.last;
      expect(ChapterFollow.pages(s3).map((p) => p.label), ['3.1', '3.2']);
      final s1 = chapter.steps.first;
      expect(ChapterFollow.pages(s1).map((p) => p.label), ['1']);
    });

    test('first open page skips finished substeps', () {
      final f = ChapterFollow(chapter, {'2a.1'}, {2: 'a'});
      expect(f.firstOpenPage(chapter.steps[1]), 2); // 2a.2
      expect(ChapterFollow(chapter, {}, {}).firstOpenPage(chapter.steps[1]), 1);
    });

    test('step facts', () {
      final a = StepFacts(chapter.steps[1]);
      expect(a.parts, ['3 substeps', '2 photos', '1 video']);
      final first = StepFacts(chapter.steps.first);
      expect(first.photos, 1);
      expect(first.handbookLinks, 1);
    });
  });

  group('references and links', () {
    test('linkedFrom names the substep that holds the link', () async {
      final shelf = electronicsShelf();
      await shelf.writeText('ESP32/First program.md',
          '## 1 Blink\n### 1.1 Prepare\nSee [IDE](../Install%20Arduino%20IDE/Windows.md).\n');
      final l = await repoFor(shelf).linkedFrom('Install Arduino IDE');
      expect(l.map((e) => (e.chapter, e.stepLabel)), [('Setup', '1'), ('First program', '1.1')]);
    });

    test('linkedFromChapter finds links to one chapter only', () async {
      final shelf = electronicsShelf();
      await shelf.writeText('ESP32/First program.md',
          '## 1 Blink\nSee [IDE](../Install%20Arduino%20IDE/Windows.md).\n');
      final repo = repoFor(shelf);
      final l = await repo.linkedFromChapter('Install Arduino IDE', 'Windows');
      expect(l.map((e) => e.chapter), ['First program']);
      expect(await repo.linkedFromChapter('Install Arduino IDE', 'macOS'), isEmpty);
    });

    test('references of a text: found, and missing ones flagged', () async {
      final repo = repoFor(electronicsShelf());
      final refs = await repo.referencesInText('ESP32', 'Setup',
          'See [a](../Install%20Arduino%20IDE/_book.md), [b](../Gone/_book.md) and [web](https://example.com).');
      expect(refs.map((r) => (r.kind, r.missing)), [(LinkKind.handbook, false), (LinkKind.handbook, true)]);
    });

    test('resolveLink: chapter, step, outside the shelf', () async {
      final repo = repoFor(electronicsShelf());
      final c = await repo.resolveLink('ESP32', 'Setup', '../Install%20Arduino%20IDE/Windows.md');
      expect((c!.kind, c.book, c.chapter, c.missing), (LinkKind.chapter, 'Install Arduino IDE', 'Windows', false));
      final s = await repo.resolveLink('ESP32', 'First program', 'Setup.md#3%20Select%20the%20board%20and%20port');
      expect((s!.kind, s.missing), (LinkKind.step, false));
      expect(await repo.resolveLink('ESP32', 'Setup', 'media/img-0001.jpg'), isNull);
    });
  });

  group('markdown blocks', () {
    test('paragraphs, lists, headings and fenced code', () {
      final b = parseMarkdownBlocks('Hello\nworld\n\n- one\n- two\n\n1. first\n\n### Title\n```\nx = 1\n\ny = 2\n```\n![](media/a.jpg)\n');
      final kinds = b.map((e) => (e as dynamic).kind.toString().split('.').last).toList();
      expect(kinds, ['paragraph', 'bullet', 'bullet', 'numbered', 'paragraph', 'code']);
      expect((b.first as dynamic).text, 'Hello world');
      expect((b[4] as dynamic).text, '**Title**');
      expect((b.last as dynamic).text, 'x = 1\n\ny = 2');
    });
  });
}
