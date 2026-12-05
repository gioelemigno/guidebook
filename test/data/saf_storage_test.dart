import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/data/data.dart';
import 'package:guidebook/data/storage/saf_storage.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

/// A small fake Android folder tree that counts native calls.
class FakeSafUtil extends SafUtil {
  FakeSafUtil(this.tree);
  final Map<String, List<String>> tree; // dir uri -> children "name" or "name/"
  int lists = 0;

  SafDocumentFile _doc(String uri, String name, bool dir) =>
      SafDocumentFile(uri: uri, name: name, isDir: dir, length: 1, lastModified: 0);

  @override
  Future<SafDocumentFile?> documentFileFromUri(String uri, bool? isDir) async =>
      _doc(uri, uri.split('/').last, true);

  @override
  Future<List<SafDocumentFile>> list(String uri) async {
    lists++;
    return [
      for (final c in tree[uri] ?? const <String>[])
        _doc('$uri/${c.replaceAll('/', '')}', c.replaceAll('/', ''), c.endsWith('/'))
    ];
  }

  @override
  Future<SafDocumentFile> child(String uri, List<String> names) =>
      throw StateError('child() walks the tree slowly and must not be used');
}

class FakeSafStream extends SafStream {
  @override
  Future<Uint8List> readFileBytes(String uri, {int? count, int? start}) async => Uint8List.fromList(utf8.encode('hello $uri'));
}

void main() {
  test('lookups inside a folder cost one listing, and writes refresh it', () async {
    final util = FakeSafUtil({
      'tree': ['Book/', 'x.txt'],
      'tree/Book': ['_book.md', 'Setup.md', 'media/'],
      'tree/Book/media': ['img-0001.jpg'],
    });
    final s = SafStorage('tree', util: util, stream: FakeSafStream());

    expect(await s.exists('Book/Setup.md'), isTrue);
    expect(await s.exists('Book/_book.md'), isTrue);
    expect(await s.exists('Book/Nope.md'), isFalse);
    expect(await s.isDir('Book/media'), isTrue);
    expect((await s.list('Book')).map((e) => e.name), containsAll(['_book.md', 'Setup.md']));
    expect(await s.readText('Book/Setup.md'), 'hello tree/Book/Setup.md');
    // Root once, Book once, media never listed.
    expect(util.lists, 2);

    await expectLater(s.list('Missing'), throwsA(isA<StorageUnavailable>()));
  });
}
