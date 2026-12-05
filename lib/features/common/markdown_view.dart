import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';

/// The Markdown of a comment, as far as the files use it (FORMAT.md section 4):
/// paragraphs, `-` and `1.` lists, headings (shown bold), **bold**, *italic*,
/// `code`, [links](target) and fenced code blocks with a copy button. Images
/// are not drawn here: a step's media is shown above its text.
class MarkdownView extends StatefulWidget {
  const MarkdownView(this.text, {super.key, required this.onLink, this.fontSize = 15});
  final String text;

  /// Called with the target exactly as written between the parentheses.
  final void Function(String target) onLink;
  final double fontSize;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

enum _Kind { paragraph, bullet, numbered, code }

class _Block {
  _Block(this.kind, this.text, [this.number]);
  final _Kind kind;
  final String text;
  final int? number;
}

/// Splits Markdown into blocks. Public for tests.
List<Object> parseMarkdownBlocks(String md) {
  final out = <_Block>[];
  final lines = md.replaceAll('\r\n', '\n').split('\n');
  final para = <String>[];
  void flush() {
    if (para.isNotEmpty) out.add(_Block(_Kind.paragraph, para.join(' ')));
    para.clear();
  }

  final fence = RegExp(r'^\s{0,3}(```|~~~)');
  final bullet = RegExp(r'^\s*[-*+]\s+(.*)$');
  final numbered = RegExp(r'^\s*(\d+)[.)]\s+(.*)$');
  final heading = RegExp(r'^\s{0,3}#{1,6}\s+(.*)$');
  final image = RegExp(r'!\[[^\]]*\]\([^)]*\)');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final f = fence.firstMatch(line);
    if (f != null) {
      flush();
      final code = <String>[];
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith(f.group(1)!)) {
        code.add(lines[i]);
        i++;
      }
      out.add(_Block(_Kind.code, code.join('\n')));
      continue;
    }
    final clean = line.replaceAll(image, '').trimRight();
    if (clean.trim().isEmpty) {
      flush();
      continue;
    }
    final b = bullet.firstMatch(clean);
    final n = numbered.firstMatch(clean);
    final h = heading.firstMatch(clean);
    if (b != null) {
      flush();
      out.add(_Block(_Kind.bullet, b.group(1)!));
    } else if (n != null) {
      flush();
      out.add(_Block(_Kind.numbered, n.group(2)!, int.parse(n.group(1)!)));
    } else if (h != null) {
      flush();
      out.add(_Block(_Kind.paragraph, '**${h.group(1)!}**'));
    } else {
      para.add(clean.trim());
    }
  }
  flush();
  return out;
}

class _MarkdownViewState extends State<MarkdownView> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  static final _inlineRe = RegExp(
      r'`([^`]+)`|\*\*(.+?)\*\*|\*(.+?)\*|(?<![A-Za-z0-9])_(.+?)_(?![A-Za-z0-9])|\[([^\]]*)\]\(([^()\s]*(?:\([^()\s]*\)[^()\s]*)*)\)');

  List<InlineSpan> _inline(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    var pos = 0;
    for (final m in _inlineRe.allMatches(s)) {
      if (m.start > pos) spans.add(TextSpan(text: s.substring(pos, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(
            text: m.group(1),
            style: const TextStyle(fontFamily: GbFonts.mono, fontSize: 13.5, backgroundColor: GbColors.card2)));
      } else if (m.group(2) != null) {
        spans.add(TextSpan(children: _inline(m.group(2)!, base), style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (m.group(3) != null || m.group(4) != null) {
        spans.add(TextSpan(
            children: _inline(m.group(3) ?? m.group(4)!, base),
            style: const TextStyle(fontStyle: FontStyle.italic)));
      } else {
        final target = m.group(6)!;
        final r = TapGestureRecognizer()..onTap = () => widget.onLink(target);
        _recognizers.add(r);
        spans.add(TextSpan(
            text: m.group(5)!.isEmpty ? target : m.group(5),
            recognizer: r,
            style: const TextStyle(color: GbColors.handbook, decoration: TextDecoration.underline)));
      }
      pos = m.end;
    }
    if (pos < s.length) spans.add(TextSpan(text: s.substring(pos)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final base = TextStyle(fontSize: widget.fontSize, height: 1.45, color: GbColors.text);
    final children = <Widget>[];
    for (final o in parseMarkdownBlocks(widget.text)) {
      final b = o as _Block;
      switch (b.kind) {
        case _Kind.code:
          children.add(_CodeBlock(b.text));
        case _Kind.paragraph:
          children.add(Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text.rich(TextSpan(children: _inline(b.text, base)), style: base)));
        case _Kind.bullet || _Kind.numbered:
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 22,
                child: b.kind == _Kind.bullet
                    ? Padding(
                        padding: EdgeInsets.only(top: widget.fontSize * 0.55, right: 10),
                        child: const Icon(Icons.circle, size: 5, color: GbColors.text))
                    : Text('${b.number}.', style: base.copyWith(color: GbColors.muted)),
              ),
              Expanded(child: Text.rich(TextSpan(children: _inline(b.text, base)), style: base)),
            ]),
          ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

/// A fenced code block with a copy button (viewer, FORMAT.md section 4).
class _CodeBlock extends StatefulWidget {
  const _CodeBlock(this.code);
  final String code;

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: GbColors.background, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
            child: Text(widget.code, style: GbText.mono.copyWith(fontSize: 13, height: 1.5, color: GbColors.text)),
          ),
        ),
        Semantics(
          button: true,
          label: 'Copy code',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _copy,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 18, color: _copied ? context.accent.main : GbColors.muted),
            ),
          ),
        ),
      ]),
    );
  }
}
