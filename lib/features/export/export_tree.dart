import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';

/// One line of "What you get".
class TreeLine {
  const TreeLine(this.text, {this.indent = 0, this.handbook = false});
  final String text;
  final int indent;

  /// Drawn in the handbook blue.
  final bool handbook;
}

/// "What you get": the file tree of an export as the boards draw it. The
/// folder the export is about lists its files one per line; handbooks and the
/// folders of a shelf export list their files on one line.
List<TreeLine> exportTree(ExportPreview p, {required Set<String> handbooks, String? primary}) {
  final byFolder = <String, List<String>>{};
  final top = <String>[];
  for (final f in p.files) {
    final i = f.indexOf('/');
    if (f.startsWith('.guidebook/') || i < 0) {
      top.add(f);
    } else {
      byFolder.putIfAbsent(f.substring(0, i), () => []).add(f.substring(i + 1));
    }
  }
  final out = <TreeLine>[for (final f in top) TreeLine(f)];
  for (final e in byFolder.entries) {
    final hb = handbooks.contains(e.key) && e.key != primary;
    final files = e.value;
    final media = files.any((f) => f.startsWith('media/'));
    final plain = [for (final f in files) if (!f.startsWith('media/')) f];
    out.add(TreeLine('${e.key}/', handbook: hb));
    if (e.key == primary) {
      for (final f in plain) {
        out.add(TreeLine(f, indent: 1));
      }
      if (media) out.add(const TreeLine('media/', indent: 1));
    } else {
      out.add(TreeLine([...plain, if (media) 'media/'].join(' · '), indent: 1, handbook: hb));
    }
  }
  return out;
}

/// The mono box with the tree.
class TreeBox extends StatelessWidget {
  const TreeBox({super.key, required this.lines});
  final List<TreeLine> lines;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final l in lines)
            Padding(
              padding: EdgeInsets.only(left: 14.0 * l.indent, bottom: 3),
              child: Text(l.text,
                  style: GbText.mono.copyWith(
                      fontSize: 13, height: 1.45, color: l.handbook ? GbColors.handbook : (l.text.startsWith('.') ? GbColors.muted : GbColors.text))),
            ),
        ]),
      );
}
