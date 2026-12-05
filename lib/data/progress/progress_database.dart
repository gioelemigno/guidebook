import 'package:drift/drift.dart';

part 'progress_database.g.dart';

/// One row per finished step or substep. Lives in the app's private database
/// (FORMAT.md section 9), never in the shelf folder.
class ProgressMarks extends Table {
  TextColumn get shelf => text()();
  TextColumn get book => text()();
  TextColumn get chapter => text()();
  TextColumn get label => text()();

  @override
  Set<Column> get primaryKey => {shelf, book, chapter, label};
}

/// The way chosen for a step that has ways (`2` -> `a`), see [ProgressStore].
class WayChoices extends Table {
  TextColumn get shelf => text()();
  TextColumn get book => text()();
  TextColumn get chapter => text()();
  IntColumn get step => integer()();
  TextColumn get letter => text()();

  @override
  Set<Column> get primaryKey => {shelf, book, chapter, step};
}

@DriftDatabase(tables: [ProgressMarks, WayChoices])
class ProgressDatabase extends _$ProgressDatabase {
  ProgressDatabase(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(wayChoices);
        },
      );
}
