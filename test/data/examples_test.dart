import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/format/book_codec.dart';

/// The example shelves in `examples/` follow the format: every `_book.md`
/// is what the app itself would write (same `## Chapters` list, same order).
void main() {
  test('example _book.md files are exactly what the app writes', () {
    final books = Directory('examples/Guidebook').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('/_book.md'));
    expect(books, isNotEmpty);
    for (final f in books) {
      final text = f.readAsStringSync();
      final meta = BookCodec.parse(text, file: f.path);
      expect(BookCodec.write(meta, existing: text, file: f.path), text, reason: f.path);
      expect(text, contains('## Chapters'), reason: f.path);
    }
  });
}
