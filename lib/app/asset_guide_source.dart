import 'package:flutter/services.dart';

import '../data/data.dart';

/// The shipped built-in shelf, read from `assets/builtin/guide/`. The files are
/// ordinary Markdown and YAML; `type.yaml` is stored as `.guidebook/type.yaml`
/// in the shelf (a dot folder is not a reliable asset name).
class AssetGuideSource implements GuideSource {
  AssetGuideSource({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;

  static const _root = 'assets/builtin/guide/';

  @override
  Future<FileMap> load() async {
    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    final out = <String, Uint8List>{};
    for (final key in manifest.listAssets()) {
      if (!key.startsWith(_root)) continue;
      final rel = Uri.decodeFull(key.substring(_root.length));
      final data = await _bundle.load(key);
      final path = rel == 'type.yaml' ? '.guidebook/type.yaml' : rel;
      out[path] = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }
    return out;
  }
}
