import 'package:yaml/yaml.dart';

import '../model/book.dart';
import 'chapters_block.dart';
import 'front_matter.dart';

/// `_book.md` reader/writer (FORMAT.md section 3). Edits only `handbook`,
/// `chapters`, `cover`, `details` and the `## Chapters` list below the front
/// matter (written from `chapters`, see [ChaptersBlock]); unknown keys and the
/// rest of the text are kept exactly.
class BookCodec {
  BookCodec._();

  static BookMeta parse(String text, {required String file}) {
    final fm = FrontMatter.parse(text, file: file);
    final hb = fm.node('handbook');
    final chapters = fm.node('chapters');
    final cover = fm.node('cover');
    final details = fm.node('details');
    return BookMeta(
      handbook: hb is YamlScalar && hb.value == true,
      chapters: chapters is YamlList
          ? [for (final n in chapters.nodes) YamlText.text(n)]
          : const [],
      cover: cover is YamlScalar && cover.value != null ? YamlText.text(cover) : null,
      details: details is YamlMap
          ? {
              for (final e in details.nodes.entries)
                YamlText.text(e.key as YamlNode): YamlText.text(e.value)
            }
          : const {},
      intro: ChaptersBlock.strip(fm.body).trim(),
    );
  }

  /// Applies [meta] on top of [existing] text (null = new file).
  /// A chapter name listed in `chapters:` with no file is dropped by the caller
  /// before this is called ("removed at the next save").
  static String write(BookMeta meta, {String? existing, required String file}) {
    final fm = existing == null
        ? FrontMatter.empty(meta.intro.isEmpty ? '' : '${meta.intro}\n')
        : FrontMatter.parse(existing, file: file);
    fm.setRaw('handbook', ['handbook: ${meta.handbook}']);
    fm.setRaw('chapters', [
      if (meta.chapters.isEmpty) 'chapters: []' else 'chapters:',
      for (final c in meta.chapters) '  - ${YamlText.scalar(c, allowNumber: false)}',
    ]);
    fm.setRaw('cover',
        meta.cover == null ? null : ['cover: ${YamlText.scalar(meta.cover!, allowNumber: false)}']);
    fm.setRaw('details', meta.details.isEmpty
        ? null
        : [
            'details:',
            for (final e in meta.details.entries)
              '  ${YamlText.scalar(e.key, allowNumber: false)}: ${YamlText.scalar(e.value)}',
          ]);
    return fm.withBody(ChaptersBlock.apply(fm.body, meta.chapters)).write();
  }
}
