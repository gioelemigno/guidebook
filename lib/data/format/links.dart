import 'paths.dart';

/// Markdown links inside chapter and book files (FORMAT.md section 5).
/// Only standard relative links `[text](path#anchor)`; never wiki links.
class LinkMatch {
  LinkMatch(this.text, this.raw, this.start, this.end);

  /// Link text.
  final String text;

  /// The target exactly as written between the parentheses.
  final String raw;

  /// Offsets of [raw] inside the scanned string.
  final int start, end;

  /// Path part (decoded) and anchor (decoded). Empty path = same file.
  String get pathPart => P.decode(_split.$1);
  String? get anchor => _split.$2 == null ? null : P.decode(_split.$2!);

  (String, String?) get _split {
    final i = raw.indexOf('#');
    return i < 0 ? (raw, null) : (raw.substring(0, i), raw.substring(i + 1));
  }

  /// External links (`https:`, `mailto:`) and absolute paths are not ours.
  bool get isExternal =>
      RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:').hasMatch(raw) || raw.startsWith('/');
}

enum LinkKind { handbook, chapter, step, other }

class LinkScanner {
  LinkScanner._();

  static final _link = RegExp(r'(?<!!)\[([^\]\n]*)\]\(([^()\s]*(?:\([^()\s]*\)[^()\s]*)*)\)');
  static final _fence = RegExp(r'^ {0,3}(```|~~~)');

  /// All links, ignoring images, fenced code blocks and inline code.
  static List<LinkMatch> scan(String md) {
    final out = <LinkMatch>[];
    var offset = 0;
    String? fence;
    for (final line in md.split('\n')) {
      final f = _fence.firstMatch(line);
      if (fence != null) {
        if (f != null && f.group(1) == fence) fence = null;
      } else if (f != null) {
        fence = f.group(1);
      } else {
        final code = _inlineCodeRanges(line);
        for (final m in _link.allMatches(line)) {
          if (code.any((r) => m.start >= r.$1 && m.start < r.$2)) continue;
          final raw = m.group(2)!;
          final start = offset + m.end - 1 - raw.length;
          out.add(LinkMatch(m.group(1)!, raw, start, start + raw.length));
        }
      }
      offset += line.length + 1;
    }
    return out;
  }

  static List<(int, int)> _inlineCodeRanges(String line) {
    final r = <(int, int)>[];
    int? open;
    for (var i = 0; i < line.length; i++) {
      if (line[i] == '`') {
        if (open == null) {
          open = i;
        } else {
          r.add((open, i + 1));
          open = null;
        }
      }
    }
    return r;
  }

  /// Rewrites link targets. [fromFileOld] is where the file lived when the
  /// links were written, [fromFileNew] where it lives now (differs when its
  /// folder was renamed). [retarget] gets the resolved old (path, anchor) and
  /// returns the new pair, or null to leave the link untouched.
  /// Returns the new text (identical when nothing changed).
  static String rewrite(
    String md, {
    required String fromFileOld,
    required String fromFileNew,
    required (String path, String? anchor)? Function(String path, String? anchor) retarget,
  }) {
    final oldDir = P.dirname(fromFileOld), newDir = P.dirname(fromFileNew);
    final edits = <(int, int, String)>[];
    for (final l in scan(md)) {
      if (l.isExternal) continue;
      final pathPart = l.pathPart;
      final resolved = pathPart.isEmpty
          ? fromFileOld
          : P.normalize(P.join(oldDir, pathPart));
      if (resolved == null) continue;
      final mapped = retarget(resolved, l.anchor);
      if (pathPart.isEmpty && mapped == null) continue; // same-file anchor moves with the file
      final (newPath, newAnchor) = mapped ?? (resolved, l.anchor);
      final unchanged = newPath == resolved && newAnchor == l.anchor;
      if (unchanged && oldDir == newDir) continue;
      final viaParent = RegExp('^\\.\\./${RegExp.escape(P.basename(newDir))}/')
          .hasMatch(pathPart);
      var rel = newPath == fromFileNew && pathPart.isEmpty
          ? ''
          : P.relative(newDir, newPath);
      if (viaParent && !rel.startsWith('../')) {
        rel = '../${P.basename(newDir)}/$rel';
      }
      final target = P.encodePath(rel) +
          (newAnchor == null ? '' : '#${P.encodeSegment(newAnchor)}');
      if (target != l.raw) edits.add((l.start, l.end, target));
    }
    if (edits.isEmpty) return md;
    final b = StringBuffer();
    var pos = 0;
    for (final e in edits) {
      b.write(md.substring(pos, e.$1));
      b.write(e.$3);
      pos = e.$2;
    }
    b.write(md.substring(pos));
    return b.toString();
  }

  /// Classifies a resolved link inside one shelf.
  static LinkKind kindOf(String resolvedPath, String? anchor) {
    if (!resolvedPath.endsWith('.md')) return LinkKind.other;
    if (P.basename(resolvedPath) == '_book.md') return LinkKind.handbook;
    return anchor != null && anchor.isNotEmpty ? LinkKind.step : LinkKind.chapter;
  }
}
