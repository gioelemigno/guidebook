import 'dart:typed_data';

import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

import 'folder_access.dart';

/// Android implementation: the system folder picker with a persistable
/// grant, plus listing through the Storage Access Framework.
class SafFolderAccess implements FolderAccess {
  SafFolderAccess({SafUtil? util}) : _util = util ?? SafUtil();
  final SafUtil _util;

  @override
  Future<PickedFolder?> pickFolder({String? startAt}) async {
    final d = await _util.pickDirectory(
      initialUri: startAt == null ? null : _documentUri(startAt),
      writePermission: true,
      persistablePermission: true,
    );
    return d == null ? null : PickedFolder(uri: d.uri, name: d.name);
  }

  @override
  Future<List<PickedFolder>> subfolders(String uri) async => [
        for (final e in await _util.list(uri))
          if (e.isDir) PickedFolder(uri: e.uri, name: e.name)
      ];

  @override
  Future<PickedFolder> createFolder(String parentUri, String name) async {
    final d = await _util.mkdirp(parentUri, [name]);
    return PickedFolder(uri: d.uri, name: d.name);
  }

  @override
  Future<void> deleteFolder(String uri) => _util.delete(uri, true);

  @override
  Future<PickedFile?> pickFile() async {
    final f = await _util.pickFile();
    return f == null ? null : PickedFile(uri: f.uri, name: f.name);
  }

  @override
  Future<Uint8List> readFile(String uri) => SafStream().readFileBytes(uri);

  @override
  Future<bool> isReachable(String uri) async {
    try {
      final d = await _util.documentFileFromUri(uri, true);
      if (d == null) return false;
      await _util.list(uri);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// `Documents/Guidebook` -> external storage document URI the picker opens at.
  static String _documentUri(String path) =>
      'content://com.android.externalstorage.documents/document/primary%3A${Uri.encodeComponent(path)}';
}
