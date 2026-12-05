import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/data.dart';
import '../data/folders/saf_folder_access.dart';
import '../data/index/file_index_cache.dart';
import '../data/progress/drift_progress_store.dart';
import '../data/progress/progress_database.dart';
import '../data/storage/saf_storage.dart';
import 'asset_guide_source.dart';
import 'media_picker.dart';
import 'settings_store.dart';

/// Everything the screens need from the data layer, created once at start-up
/// (or by tests with fakes). Screens never build storage, database or
/// repositories themselves; they ask here (docs/ARCHITECTURE.md, "Wiring").
class AppServices {
  AppServices({
    required this.progress,
    required this.drawings,
    required this.typeStore,
    required this.media,
    required this.indexer,
    required this.folders,
    required this.registry,
    required this.settings,
    required this.storageFactory,
    this.guideSource = const _NoGuide(),
  }) {
    library = LibraryService(
      access: folders,
      registry: registry,
      storageFor: storageFactory,
      repositoryFor: repository,
    );
    types = TypeLibrary(typeStore, library);
    opener = ShelfOpener(library, types);
    builtIn = BuiltInGuide(source: guideSource, library: library, registry: registry, storageFor: storageFactory);
  }

  final ProgressStore progress;
  final DrawingStore drawings;
  final TypeStore typeStore;

  /// Gallery and camera (a fake in tests).
  final MediaPicker media;
  final ShelfIndexer indexer;
  final FolderAccess folders;
  final ShelfRegistry registry;
  final SettingsStore settings;

  /// Creates the storage for a folder handle (SAF in the app, memory in tests).
  final ShelfStorage Function(String uri) storageFactory;

  late final LibraryService library;

  /// The global shelf types ("Shelf types" in the Library).
  late final TypeLibrary types;
  late final ShelfOpener opener;

  /// Where the shipped files of the built-in shelf come from (assets in the app).
  final GuideSource guideSource;

  /// The built-in shelf "Application software" and its restore.
  late final BuiltInGuide builtIn;

  /// Goes up whenever the reader's progress changes, so lists that show it
  /// (chapter, book) refresh while a viewer is open above them.
  final ValueNotifier<int> progressRevision = ValueNotifier(0);
  void progressChanged() => progressRevision.value++;

  /// The repository of one shelf. Progress and index are keyed by [ShelfRef.id].
  ShelfRepository repository(ShelfRef ref) =>
      ShelfRepository(storageFactory(ref.uri), progress: progress, shelfKey: ref.id, drawings: drawings);

  /// Deletes a shelf: its folder, and the progress and drawings kept in the app.
  Future<void> deleteShelf(ShelfRef ref) async {
    await library.deleteShelf(ref);
    await progress.deleteShelf(ref.id);
    await drawings.deleteShelf(ref.id);
    progressChanged();
  }

  /// Exports of one shelf (shelf, book or chapter as a zip or folder).
  Exporter exporter(ShelfRef ref) => Exporter(repository(ref), shelfName: ref.name);

  /// Imports a book or handbook into one shelf.
  Importer importer(ShelfRef ref) => Importer(repository(ref));

  static Future<AppServices> open() async {
    final support = await getApplicationSupportDirectory();
    final prefs = await SharedPreferences.getInstance();
    final db = ProgressDatabase(driftDatabase(name: 'guidebook_progress'));
    return AppServices(
      progress: DriftProgressStore(db),
      drawings: FileDrawingStore(Directory('${support.path}/drawings')),
      typeStore: FileTypeStore(Directory('${support.path}/types')),
      media: SystemMediaPicker(),
      indexer: ShelfIndexer(FileIndexCache(Directory('${support.path}/index'))),
      folders: SafFolderAccess(),
      registry: ShelfRegistry(prefs),
      settings: SettingsStore(prefs),
      storageFactory: SafStorage.new,
      guideSource: AssetGuideSource(),
    );
  }
}

/// Gives widgets access to [AppServices]: `AppScope.of(context).library`.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});
  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope old) => services != old.services;
}

/// No shipped files (tests that do not care about the built-in shelf).
class _NoGuide implements GuideSource {
  const _NoGuide();
  @override
  Future<FileMap> load() async => {};
}
