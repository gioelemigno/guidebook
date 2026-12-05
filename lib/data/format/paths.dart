/// Tiny POSIX path helpers for shelf-relative paths (always `/`, no leading `/`).
/// Pure Dart so the format layer stays testable without Flutter.
class P {
  P._();

  static String join(String a, String b) {
    if (a.isEmpty) return b;
    if (b.isEmpty) return a;
    return '$a/$b';
  }

  static String joinAll(List<String> parts) =>
      parts.where((e) => e.isNotEmpty).join('/');

  static List<String> split(String p) =>
      p.split('/').where((e) => e.isNotEmpty).toList();

  static String dirname(String p) {
    final i = p.lastIndexOf('/');
    return i < 0 ? '' : p.substring(0, i);
  }

  static String basename(String p) {
    final i = p.lastIndexOf('/');
    return i < 0 ? p : p.substring(i + 1);
  }

  /// Resolves `.` and `..` segments. Returns null if it climbs above the root.
  static String? normalize(String p) {
    final out = <String>[];
    for (final s in p.split('/')) {
      if (s.isEmpty || s == '.') continue;
      if (s == '..') {
        if (out.isEmpty) return null;
        out.removeLast();
      } else {
        out.add(s);
      }
    }
    return out.join('/');
  }

  /// Relative path from directory [fromDir] to file/dir [to].
  static String relative(String fromDir, String to) {
    final a = split(fromDir), b = split(to);
    var i = 0;
    while (i < a.length && i < b.length - 1 && a[i] == b[i]) {
      i++;
    }
    return [...List.filled(a.length - i, '..'), ...b.sublist(i)].join('/');
  }

  static bool isUnder(String path, String dir) =>
      path == dir || path.startsWith('$dir/');

  /// Replaces the prefix [from] with [to] when [path] is at or under [from].
  static String? moveUnder(String path, String from, String to) {
    if (path == from) return to;
    if (path.startsWith('$from/')) return '$to${path.substring(from.length)}';
    return null;
  }

  // ---- percent encoding used in Markdown link targets (FORMAT.md section 5)

  /// Encodes one path segment: space, parentheses, `%` and `#` only, so links
  /// stay readable and valid in Markdown (`Install%20Arduino%20IDE`).
  static String encodeSegment(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      switch (r) {
        case 0x20:
          b.write('%20');
        case 0x28:
          b.write('%28');
        case 0x29:
          b.write('%29');
        case 0x25:
          b.write('%25');
        case 0x23:
          b.write('%23');
        default:
          b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  static String encodePath(String p) =>
      p.split('/').map(encodeSegment).join('/');

  /// Tolerant decode: a bad escape leaves the text as written.
  static String decode(String s) {
    try {
      return Uri.decodeComponent(s);
    } catch (_) {
      return s;
    }
  }
}
