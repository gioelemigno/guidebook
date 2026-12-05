import 'paths.dart';

/// The list of chapters the app keeps in the text of `_book.md`, so any
/// Markdown editor can jump from the book to a chapter:
///
/// ```
/// ## Chapters
///
/// 1. [Setup](Setup.md)
/// 2. [First program](First%20program.md)
/// ```
///
/// It is always written from `chapters:` (same order). Text above and below
/// it is left alone; the block is the `## Chapters` line plus the numbered
/// lines that follow it.
class ChaptersBlock {
  ChaptersBlock._();

  static const heading = '## Chapters';
  static final _item = RegExp(r'^\d+\.\s');

  /// Start and end (exclusive) line of the block in [lines], or null.
  static (int, int)? _find(List<String> lines) {
    final start = lines.indexWhere((l) => l.trimRight() == heading);
    if (start < 0) return null;
    var end = start + 1;
    var lastItem = start;
    while (end < lines.length && (lines[end].trim().isEmpty || _item.hasMatch(lines[end]))) {
      if (lines[end].trim().isNotEmpty) lastItem = end;
      end++;
    }
    return (start, lastItem + 1);
  }

  /// The body without the block (what the app shows as the introduction).
  static String strip(String body) {
    final lines = body.split('\n');
    final f = _find(lines);
    if (f == null) return body;
    final rest = [...lines.sublist(0, f.$1), ...lines.sublist(f.$2)];
    return rest.join('\n');
  }

  /// [body] with the block written for [chapters] (replaced, added after the
  /// text, or removed when there are no chapters).
  static String apply(String body, List<String> chapters) {
    final lines = body.split('\n');
    final f = _find(lines);
    final block = [
      heading,
      '',
      for (var i = 0; i < chapters.length; i++) '${i + 1}. [${chapters[i]}](${P.encodePath('${chapters[i]}.md')})',
    ];
    if (f != null) {
      final before = lines.sublist(0, f.$1);
      final after = lines.sublist(f.$2);
      if (chapters.isEmpty) {
        final out = [...before, ...after].join('\n').trimRight();
        return out.isEmpty ? '' : '$out\n';
      }
      return [...before, ...block, ...after].join('\n');
    }
    if (chapters.isEmpty) return body;
    final text = body.trimRight();
    return text.isEmpty ? '${block.join('\n')}\n' : '$text\n\n${block.join('\n')}\n';
  }
}
