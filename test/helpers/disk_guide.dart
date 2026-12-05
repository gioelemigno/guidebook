import 'dart:io';
import 'dart:typed_data';

import 'package:guidebook/data/data.dart';

/// The real shipped files, read from disk like the asset bundle would.
class DiskGuide implements GuideSource {
  @override
  Future<FileMap> load() async {
    const root = 'assets/builtin/guide';
    final out = <String, List<int>>{};
    for (final e in Directory(root).listSync(recursive: true).whereType<File>()) {
      final rel = e.path.substring(root.length + 1);
      out[rel == 'type.yaml' ? '.guidebook/type.yaml' : rel] = e.readAsBytesSync();
    }
    return {for (final e in out.entries) e.key: Uint8List.fromList(e.value)};
  }
}
