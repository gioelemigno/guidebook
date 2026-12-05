/// Public surface of the data layer. Features import this file, never the
/// files inside `data/` directly (see docs/ARCHITECTURE.md).
library;

export 'drawings/drawing_store.dart';
export 'format/chapter_ops.dart';
export 'format/format_problem.dart';
export 'format/links.dart' show LinkKind;
export 'format/names.dart';
export 'index/shelf_index.dart';
export 'model/model.dart';
export 'progress/chapter_follow.dart';
export 'progress/progress_store.dart';
export 'repository/shelf_repository.dart';
export 'storage/shelf_storage.dart';
export 'types/type_library.dart';
export 'types/type_store.dart';
export 'folders/folder_access.dart';
export 'folders/library_service.dart';
export 'builtin/builtin_guide.dart';
export 'folders/shelf_registry.dart';
export 'transfer/exporter.dart';
export 'transfer/file_map.dart';
export 'transfer/importer.dart';
export 'transfer/shelf_opener.dart';
