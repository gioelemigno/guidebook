import '../model/chapter.dart';

/// Parses and writes chapter files (FORMAT.md section 4).
///
/// Lossless rule (section 13): anything that is not a numbered step or
/// substep heading (an unnumbered `##`, a `####`, callouts, code) stays in the
/// text of the step above and is written back exactly as read. Headings inside
/// fenced code blocks are never headings.
class ChapterCodec {
  ChapterCodec._();

  static final _step = RegExp(r'^(\d+)([a-z])?(?:\s+(.*))?$');
  static final _sub = RegExp(r'^\d+[a-z]?\.(\d+)(?:\s+(.*))?$');
  static final _media = RegExp(r'^!\[([^\]]*)\]\(([^)\s]+)\)\s*$');
  static final _fence = RegExp(r'^ {0,3}(```|~~~)');
  static final _fieldsHead = RegExp(r'^\|\s*Field\s*\|\s*Value\s*\|\s*$');
  static final _tableRule = RegExp(r'^\|\s*:?-+:?\s*\|\s*:?-+:?\s*\|\s*$');

  static Chapter parse(String text) {
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    final intro = <String>[];
    final steps = <_StepB>[];
    var target = intro; // where body lines go
    String? fence;

    for (final line in lines) {
      final f = _fence.firstMatch(line);
      if (fence != null) {
        if (f != null && f.group(1) == fence) fence = null;
        target.add(line);
        continue;
      }
      if (f != null) {
        fence = f.group(1);
        target.add(line);
        continue;
      }
      if (line.startsWith('## ')) {
        final m = _step.firstMatch(line.substring(3).trim());
        if (m != null) {
          final b = _StepB(int.parse(m.group(1)!), m.group(2), (m.group(3) ?? '').trim());
          steps.add(b);
          target = b.lines;
          continue;
        }
      } else if (line.startsWith('### ') && steps.isNotEmpty) {
        final m = _sub.firstMatch(line.substring(4).trim());
        if (m != null) {
          final b = _SubB(int.parse(m.group(1)!), (m.group(2) ?? '').trim());
          steps.last.subs.add(b);
          target = b.lines;
          continue;
        }
      }
      target.add(line);
    }

    return Chapter(
      intro: _trimBlank(intro).join('\n'),
      steps: [
        for (final s in steps)
          () {
            final body = _body(s.lines);
            return Step(
              number: s.number,
              letter: s.letter,
              title: s.title,
              media: body.media,
              fields: body.fields,
              comment: body.comment,
              substeps: [
                for (final u in s.subs)
                  () {
                    final ub = _body(u.lines);
                    return Substep(number: u.number, title: u.title, media: ub.media, fields: ub.fields, comment: ub.comment);
                  }()
              ],
            );
          }()
      ],
    );
  }

  /// Canonical text: UTF-8, `\n`, a blank line before every `##`, substep
  /// headings directly after the step text (as in the FORMAT.md example).
  static String write(Chapter c) {
    final b = StringBuffer();
    if (c.intro.trim().isNotEmpty) b.write('${c.intro.trim()}\n');
    for (final s in c.steps) {
      if (b.isNotEmpty) b.write('\n');
      b.write('## ${s.heading}\n');
      _writeBody(b, s.media, s.fields, s.comment);
      for (final u in s.substeps) {
        b.write('### ${s.substepHeading(u)}\n');
        _writeBody(b, u.media, u.fields, u.comment);
      }
    }
    return b.toString();
  }

  static void _writeBody(StringBuffer b, List<MediaRef> media, Map<String, String> fields, String comment) {
    for (final m in media) {
      b.write('![${m.alt}](${m.path})\n');
    }
    final filled = [for (final e in fields.entries) if (e.value.trim().isNotEmpty) e];
    if (filled.isNotEmpty) {
      // A blank line on both sides: Markdown readers need it to see a table.
      if (media.isNotEmpty) b.write('\n');
      b.write('| Field | Value |\n|---|---|\n');
      for (final e in filled) {
        b.write('| ${_cell(e.key)} | ${_cell(e.value)} |\n');
      }
      if (comment.trim().isNotEmpty) b.write('\n');
    }
    if (comment.trim().isNotEmpty) b.write('${comment.trimRight()}\n');
  }

  /// One table cell: a single line, `|` written as `\|`.
  static String _cell(String v) => v.trim().replaceAll(RegExp(r'\s*\n\s*'), ' ').replaceAll('|', r'\|');

  static List<String> _cells(String row) {
    var r = row.trim();
    if (r.startsWith('|')) r = r.substring(1);
    if (r.endsWith('|') && !r.endsWith(r'\|')) r = r.substring(0, r.length - 1);
    return [for (final c in r.split(RegExp(r'(?<!\\)\|'))) c.trim().replaceAll(r'\|', '|')];
  }

  /// Leading media lines, then an optional `Field | Value` table, then the
  /// rest as comment.
  static ({List<MediaRef> media, Map<String, String> fields, String comment}) _body(List<String> raw) {
    final lines = _trimBlank(raw);
    final media = <MediaRef>[];
    var i = 0;
    while (i < lines.length) {
      if (lines[i].trim().isEmpty) {
        i++;
        continue;
      }
      final m = _media.firstMatch(lines[i]);
      if (m == null) break;
      media.add(MediaRef(m.group(2)!, alt: m.group(1)!));
      i++;
    }
    final fields = <String, String>{};
    if (i + 1 < lines.length && _fieldsHead.hasMatch(lines[i].trim()) && _tableRule.hasMatch(lines[i + 1].trim())) {
      i += 2;
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        final c = _cells(lines[i]);
        if (c.length >= 2 && c[0].isNotEmpty && c[1].isNotEmpty) fields[c[0]] = c[1];
        i++;
      }
    }
    return (media: media, fields: fields, comment: _trimBlank(lines.sublist(i)).join('\n'));
  }

  static List<String> _trimBlank(List<String> l) {
    var a = 0, z = l.length;
    while (a < z && l[a].trim().isEmpty) {
      a++;
    }
    while (z > a && l[z - 1].trim().isEmpty) {
      z--;
    }
    return l.sublist(a, z);
  }
}

class _StepB {
  _StepB(this.number, this.letter, this.title);
  final int number;
  final String? letter;
  final String title;
  final lines = <String>[];
  final subs = <_SubB>[];
}

class _SubB {
  _SubB(this.number, this.title);
  final int number;
  final String title;
  final lines = <String>[];
}
