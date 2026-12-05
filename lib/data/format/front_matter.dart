import 'package:yaml/yaml.dart';

import 'format_problem.dart';

/// Front matter of a Markdown file that keeps every key it does not edit
/// exactly as written (FORMAT.md sections 3 and 13). Top-level keys are held
/// as raw text blocks; only blocks for keys we set are regenerated.
class FrontMatter {
  FrontMatter._(this._blocks, this.body, this.hadFrontMatter);

  final List<_Block> _blocks;

  /// Everything after the closing `---`, untouched.
  final String body;
  final bool hadFrontMatter;

  static final _keyLine = RegExp(r'^([^\s#:][^:]*?)\s*:(\s|$)');

  /// [file] is only used in error messages.
  static FrontMatter parse(String text, {required String file}) {
    final t = text.replaceAll('\r\n', '\n');
    if (!(t.startsWith('---\n') || t == '---')) {
      return FrontMatter._([], t, false);
    }
    final lines = t.split('\n');
    var end = -1;
    for (var i = 1; i < lines.length; i++) {
      if (lines[i].trimRight() == '---' || lines[i].trimRight() == '...') {
        end = i;
        break;
      }
    }
    if (end < 0) {
      throw FormatProblem(file: file, line: 1, message: 'The front matter starts with --- but is never closed');
    }
    final yamlLines = lines.sublist(1, end);
    // Validate the whole block so a broken file is reported, never rewritten.
    try {
      final doc = loadYaml(yamlLines.join('\n'));
      if (doc != null && doc is! YamlMap) {
        throw FormatProblem(file: file, line: 2, message: 'The front matter must be a list of key: value lines');
      }
    } on YamlException catch (e) {
      throw FormatProblem(
          file: file,
          line: (e.span?.start.line ?? 0) + 2,
          message: e.message);
    }
    final blocks = <_Block>[];
    for (final l in yamlLines) {
      final m = _keyLine.firstMatch(l);
      final indented = l.startsWith(' ') || l.startsWith('\t') || l.startsWith('-');
      if (m != null && !indented) {
        blocks.add(_Block(m.group(1)!.trim(), [l]));
      } else if (indented && blocks.isNotEmpty && blocks.last.key != null) {
        blocks.last.lines.add(l); // value of the previous key
      } else {
        blocks.add(_Block(null, [l])); // comment or blank line: kept as is
      }
    }
    final body = lines.sublist(end + 1).join('\n');
    return FrontMatter._(blocks, body, true);
  }

  bool has(String key) => _blocks.any((b) => b.key == key);

  /// The parsed value of [key] (YAML node), or null.
  YamlNode? node(String key) {
    final b = _blocks.where((b) => b.key == key);
    if (b.isEmpty) return null;
    final doc = loadYamlNode(b.first.lines.join('\n'));
    return doc is YamlMap ? doc.nodes[key] : null;
  }

  /// Replaces or appends the block for [key] with already formatted [yamlLines]
  /// (for example `['cover: media/cover.jpg']`). Passing null removes it.
  void setRaw(String key, List<String>? yamlLines) {
    final i = _blocks.indexWhere((b) => b.key == key);
    if (yamlLines == null) {
      if (i >= 0) _blocks.removeAt(i);
    } else if (i >= 0) {
      _blocks[i] = _Block(key, yamlLines);
    } else {
      _blocks.add(_Block(key, yamlLines));
    }
  }

  /// The same front matter with another text below it.
  FrontMatter withBody(String text) => FrontMatter._(_blocks, text, hadFrontMatter);

  /// UTF-8 text with `\n`. Untouched blocks are written byte for byte.
  String write() {
    final b = StringBuffer('---\n');
    for (final blk in _blocks) {
      for (final l in blk.lines) {
        b.write('$l\n');
      }
    }
    b.write('---\n');
    var rest = body;
    if (rest.isNotEmpty) b.write(rest.endsWith('\n') ? rest : '$rest\n');
    return b.toString();
  }

  /// Start a new, empty front matter for a file that had none.
  static FrontMatter empty([String body = '']) => FrontMatter._([], body, false);
}

class _Block {
  _Block(this.key, this.lines);
  final String? key;
  final List<String> lines;
}

/// YAML scalar helpers shared by the codecs.
class YamlText {
  YamlText._();

  static final _plainSafe = RegExp(r"^[\p{L}\p{N}][\p{L}\p{N} _.()+&'/-]*$", unicode: true);
  static final _reserved = RegExp(r'^(true|false|yes|no|on|off|null|~)$', caseSensitive: false);
  static final _number = RegExp(r'^[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?$');

  /// Plain when safe; numbers stay plain so `Clock: 240` round-trips as typed;
  /// everything else is double-quoted.
  static String scalar(String s, {bool allowNumber = true}) {
    if (s.isEmpty) return '""';
    if (_number.hasMatch(s)) return allowNumber ? s : '"$s"';
    if (_plainSafe.hasMatch(s) && !_reserved.hasMatch(s) && !s.endsWith(' ')) return s;
    return '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\n', r'\n')}"';
  }

  /// Source text of a scalar node (so `1.50` stays `1.50`), else its value.
  static String text(YamlNode n) {
    if (n is YamlScalar) {
      final v = n.value;
      if (v == null) return '';
      if (v is String) return v;
      return n.span.text;
    }
    return n.toString();
  }
}
