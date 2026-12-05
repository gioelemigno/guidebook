import 'dart:typed_data';

/// A folder the user granted through the system picker.
class PickedFolder {
  const PickedFolder({required this.uri, required this.name});

  /// Opaque handle (Android tree/document URI). Used as the shelf id.
  final String uri;

  /// Last path segment, shown to the user.
  final String name;
}

/// A file the user picked with the system file picker (an exported .zip, a type file).
class PickedFile {
  const PickedFile({required this.uri, required this.name});
  final String uri;
  final String name;
}

/// Platform part of folder access (FORMAT.md section 12). The implementation
/// for Android is [SafFolderAccess]; tests use a fake. Reading and writing the
/// files inside a folder is [ShelfStorage], not this class.
abstract class FolderAccess {
  /// Opens the system folder picker. [startAt] is a hint such as
  /// `Documents/Guidebook`. Returns null when the user cancels. The grant is
  /// persisted by the platform.
  Future<PickedFolder?> pickFolder({String? startAt});

  /// Direct subfolders (one level) of a granted folder.
  Future<List<PickedFolder>> subfolders(String uri);

  /// True while the folder can still be read.
  Future<bool> isReachable(String uri);

  /// Creates the folder [name] inside [parentUri] (or returns it if it exists).
  Future<PickedFolder> createFolder(String parentUri, String name);

  /// Deletes the folder and everything in it.
  Future<void> deleteFolder(String uri);

  /// Opens the system file picker. Returns null when the user cancels.
  Future<PickedFile?> pickFile();

  /// Whole content of a picked file.
  Future<Uint8List> readFile(String uri);
}

/// Readable form of a folder URI for "Documents/Guidebook/Electronic boards".
/// Falls back to the raw text when it is not an Android document URI.
String displayPath(String uri) {
  final decoded = Uri.decodeFull(uri);
  final i = decoded.lastIndexOf(':');
  if (i < 0 || !decoded.contains('document') && !decoded.contains('tree')) return decoded;
  final tail = decoded.substring(i + 1);
  return tail.startsWith('//') ? decoded : tail;
}
