// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'progress_database.dart';

// ignore_for_file: type=lint
class $ProgressMarksTable extends ProgressMarks
    with TableInfo<$ProgressMarksTable, ProgressMark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressMarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _shelfMeta = const VerificationMeta('shelf');
  @override
  late final GeneratedColumn<String> shelf = GeneratedColumn<String>(
    'shelf',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookMeta = const VerificationMeta('book');
  @override
  late final GeneratedColumn<String> book = GeneratedColumn<String>(
    'book',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterMeta = const VerificationMeta(
    'chapter',
  );
  @override
  late final GeneratedColumn<String> chapter = GeneratedColumn<String>(
    'chapter',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [shelf, book, chapter, label];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_marks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressMark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('shelf')) {
      context.handle(
        _shelfMeta,
        shelf.isAcceptableOrUnknown(data['shelf']!, _shelfMeta),
      );
    } else if (isInserting) {
      context.missing(_shelfMeta);
    }
    if (data.containsKey('book')) {
      context.handle(
        _bookMeta,
        book.isAcceptableOrUnknown(data['book']!, _bookMeta),
      );
    } else if (isInserting) {
      context.missing(_bookMeta);
    }
    if (data.containsKey('chapter')) {
      context.handle(
        _chapterMeta,
        chapter.isAcceptableOrUnknown(data['chapter']!, _chapterMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {shelf, book, chapter, label};
  @override
  ProgressMark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressMark(
      shelf: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shelf'],
      )!,
      book: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book'],
      )!,
      chapter: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
    );
  }

  @override
  $ProgressMarksTable createAlias(String alias) {
    return $ProgressMarksTable(attachedDatabase, alias);
  }
}

class ProgressMark extends DataClass implements Insertable<ProgressMark> {
  final String shelf;
  final String book;
  final String chapter;
  final String label;
  const ProgressMark({
    required this.shelf,
    required this.book,
    required this.chapter,
    required this.label,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['shelf'] = Variable<String>(shelf);
    map['book'] = Variable<String>(book);
    map['chapter'] = Variable<String>(chapter);
    map['label'] = Variable<String>(label);
    return map;
  }

  ProgressMarksCompanion toCompanion(bool nullToAbsent) {
    return ProgressMarksCompanion(
      shelf: Value(shelf),
      book: Value(book),
      chapter: Value(chapter),
      label: Value(label),
    );
  }

  factory ProgressMark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressMark(
      shelf: serializer.fromJson<String>(json['shelf']),
      book: serializer.fromJson<String>(json['book']),
      chapter: serializer.fromJson<String>(json['chapter']),
      label: serializer.fromJson<String>(json['label']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'shelf': serializer.toJson<String>(shelf),
      'book': serializer.toJson<String>(book),
      'chapter': serializer.toJson<String>(chapter),
      'label': serializer.toJson<String>(label),
    };
  }

  ProgressMark copyWith({
    String? shelf,
    String? book,
    String? chapter,
    String? label,
  }) => ProgressMark(
    shelf: shelf ?? this.shelf,
    book: book ?? this.book,
    chapter: chapter ?? this.chapter,
    label: label ?? this.label,
  );
  ProgressMark copyWithCompanion(ProgressMarksCompanion data) {
    return ProgressMark(
      shelf: data.shelf.present ? data.shelf.value : this.shelf,
      book: data.book.present ? data.book.value : this.book,
      chapter: data.chapter.present ? data.chapter.value : this.chapter,
      label: data.label.present ? data.label.value : this.label,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressMark(')
          ..write('shelf: $shelf, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(shelf, book, chapter, label);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressMark &&
          other.shelf == this.shelf &&
          other.book == this.book &&
          other.chapter == this.chapter &&
          other.label == this.label);
}

class ProgressMarksCompanion extends UpdateCompanion<ProgressMark> {
  final Value<String> shelf;
  final Value<String> book;
  final Value<String> chapter;
  final Value<String> label;
  final Value<int> rowid;
  const ProgressMarksCompanion({
    this.shelf = const Value.absent(),
    this.book = const Value.absent(),
    this.chapter = const Value.absent(),
    this.label = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressMarksCompanion.insert({
    required String shelf,
    required String book,
    required String chapter,
    required String label,
    this.rowid = const Value.absent(),
  }) : shelf = Value(shelf),
       book = Value(book),
       chapter = Value(chapter),
       label = Value(label);
  static Insertable<ProgressMark> custom({
    Expression<String>? shelf,
    Expression<String>? book,
    Expression<String>? chapter,
    Expression<String>? label,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (shelf != null) 'shelf': shelf,
      if (book != null) 'book': book,
      if (chapter != null) 'chapter': chapter,
      if (label != null) 'label': label,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressMarksCompanion copyWith({
    Value<String>? shelf,
    Value<String>? book,
    Value<String>? chapter,
    Value<String>? label,
    Value<int>? rowid,
  }) {
    return ProgressMarksCompanion(
      shelf: shelf ?? this.shelf,
      book: book ?? this.book,
      chapter: chapter ?? this.chapter,
      label: label ?? this.label,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (shelf.present) {
      map['shelf'] = Variable<String>(shelf.value);
    }
    if (book.present) {
      map['book'] = Variable<String>(book.value);
    }
    if (chapter.present) {
      map['chapter'] = Variable<String>(chapter.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressMarksCompanion(')
          ..write('shelf: $shelf, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('label: $label, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WayChoicesTable extends WayChoices
    with TableInfo<$WayChoicesTable, WayChoice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WayChoicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _shelfMeta = const VerificationMeta('shelf');
  @override
  late final GeneratedColumn<String> shelf = GeneratedColumn<String>(
    'shelf',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookMeta = const VerificationMeta('book');
  @override
  late final GeneratedColumn<String> book = GeneratedColumn<String>(
    'book',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterMeta = const VerificationMeta(
    'chapter',
  );
  @override
  late final GeneratedColumn<String> chapter = GeneratedColumn<String>(
    'chapter',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _letterMeta = const VerificationMeta('letter');
  @override
  late final GeneratedColumn<String> letter = GeneratedColumn<String>(
    'letter',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [shelf, book, chapter, step, letter];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'way_choices';
  @override
  VerificationContext validateIntegrity(
    Insertable<WayChoice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('shelf')) {
      context.handle(
        _shelfMeta,
        shelf.isAcceptableOrUnknown(data['shelf']!, _shelfMeta),
      );
    } else if (isInserting) {
      context.missing(_shelfMeta);
    }
    if (data.containsKey('book')) {
      context.handle(
        _bookMeta,
        book.isAcceptableOrUnknown(data['book']!, _bookMeta),
      );
    } else if (isInserting) {
      context.missing(_bookMeta);
    }
    if (data.containsKey('chapter')) {
      context.handle(
        _chapterMeta,
        chapter.isAcceptableOrUnknown(data['chapter']!, _chapterMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterMeta);
    }
    if (data.containsKey('step')) {
      context.handle(
        _stepMeta,
        step.isAcceptableOrUnknown(data['step']!, _stepMeta),
      );
    } else if (isInserting) {
      context.missing(_stepMeta);
    }
    if (data.containsKey('letter')) {
      context.handle(
        _letterMeta,
        letter.isAcceptableOrUnknown(data['letter']!, _letterMeta),
      );
    } else if (isInserting) {
      context.missing(_letterMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {shelf, book, chapter, step};
  @override
  WayChoice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WayChoice(
      shelf: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shelf'],
      )!,
      book: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book'],
      )!,
      chapter: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter'],
      )!,
      step: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}step'],
      )!,
      letter: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}letter'],
      )!,
    );
  }

  @override
  $WayChoicesTable createAlias(String alias) {
    return $WayChoicesTable(attachedDatabase, alias);
  }
}

class WayChoice extends DataClass implements Insertable<WayChoice> {
  final String shelf;
  final String book;
  final String chapter;
  final int step;
  final String letter;
  const WayChoice({
    required this.shelf,
    required this.book,
    required this.chapter,
    required this.step,
    required this.letter,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['shelf'] = Variable<String>(shelf);
    map['book'] = Variable<String>(book);
    map['chapter'] = Variable<String>(chapter);
    map['step'] = Variable<int>(step);
    map['letter'] = Variable<String>(letter);
    return map;
  }

  WayChoicesCompanion toCompanion(bool nullToAbsent) {
    return WayChoicesCompanion(
      shelf: Value(shelf),
      book: Value(book),
      chapter: Value(chapter),
      step: Value(step),
      letter: Value(letter),
    );
  }

  factory WayChoice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WayChoice(
      shelf: serializer.fromJson<String>(json['shelf']),
      book: serializer.fromJson<String>(json['book']),
      chapter: serializer.fromJson<String>(json['chapter']),
      step: serializer.fromJson<int>(json['step']),
      letter: serializer.fromJson<String>(json['letter']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'shelf': serializer.toJson<String>(shelf),
      'book': serializer.toJson<String>(book),
      'chapter': serializer.toJson<String>(chapter),
      'step': serializer.toJson<int>(step),
      'letter': serializer.toJson<String>(letter),
    };
  }

  WayChoice copyWith({
    String? shelf,
    String? book,
    String? chapter,
    int? step,
    String? letter,
  }) => WayChoice(
    shelf: shelf ?? this.shelf,
    book: book ?? this.book,
    chapter: chapter ?? this.chapter,
    step: step ?? this.step,
    letter: letter ?? this.letter,
  );
  WayChoice copyWithCompanion(WayChoicesCompanion data) {
    return WayChoice(
      shelf: data.shelf.present ? data.shelf.value : this.shelf,
      book: data.book.present ? data.book.value : this.book,
      chapter: data.chapter.present ? data.chapter.value : this.chapter,
      step: data.step.present ? data.step.value : this.step,
      letter: data.letter.present ? data.letter.value : this.letter,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WayChoice(')
          ..write('shelf: $shelf, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('step: $step, ')
          ..write('letter: $letter')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(shelf, book, chapter, step, letter);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WayChoice &&
          other.shelf == this.shelf &&
          other.book == this.book &&
          other.chapter == this.chapter &&
          other.step == this.step &&
          other.letter == this.letter);
}

class WayChoicesCompanion extends UpdateCompanion<WayChoice> {
  final Value<String> shelf;
  final Value<String> book;
  final Value<String> chapter;
  final Value<int> step;
  final Value<String> letter;
  final Value<int> rowid;
  const WayChoicesCompanion({
    this.shelf = const Value.absent(),
    this.book = const Value.absent(),
    this.chapter = const Value.absent(),
    this.step = const Value.absent(),
    this.letter = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WayChoicesCompanion.insert({
    required String shelf,
    required String book,
    required String chapter,
    required int step,
    required String letter,
    this.rowid = const Value.absent(),
  }) : shelf = Value(shelf),
       book = Value(book),
       chapter = Value(chapter),
       step = Value(step),
       letter = Value(letter);
  static Insertable<WayChoice> custom({
    Expression<String>? shelf,
    Expression<String>? book,
    Expression<String>? chapter,
    Expression<int>? step,
    Expression<String>? letter,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (shelf != null) 'shelf': shelf,
      if (book != null) 'book': book,
      if (chapter != null) 'chapter': chapter,
      if (step != null) 'step': step,
      if (letter != null) 'letter': letter,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WayChoicesCompanion copyWith({
    Value<String>? shelf,
    Value<String>? book,
    Value<String>? chapter,
    Value<int>? step,
    Value<String>? letter,
    Value<int>? rowid,
  }) {
    return WayChoicesCompanion(
      shelf: shelf ?? this.shelf,
      book: book ?? this.book,
      chapter: chapter ?? this.chapter,
      step: step ?? this.step,
      letter: letter ?? this.letter,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (shelf.present) {
      map['shelf'] = Variable<String>(shelf.value);
    }
    if (book.present) {
      map['book'] = Variable<String>(book.value);
    }
    if (chapter.present) {
      map['chapter'] = Variable<String>(chapter.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (letter.present) {
      map['letter'] = Variable<String>(letter.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WayChoicesCompanion(')
          ..write('shelf: $shelf, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('step: $step, ')
          ..write('letter: $letter, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ProgressDatabase extends GeneratedDatabase {
  _$ProgressDatabase(QueryExecutor e) : super(e);
  $ProgressDatabaseManager get managers => $ProgressDatabaseManager(this);
  late final $ProgressMarksTable progressMarks = $ProgressMarksTable(this);
  late final $WayChoicesTable wayChoices = $WayChoicesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    progressMarks,
    wayChoices,
  ];
}

typedef $$ProgressMarksTableCreateCompanionBuilder =
    ProgressMarksCompanion Function({
      required String shelf,
      required String book,
      required String chapter,
      required String label,
      Value<int> rowid,
    });
typedef $$ProgressMarksTableUpdateCompanionBuilder =
    ProgressMarksCompanion Function({
      Value<String> shelf,
      Value<String> book,
      Value<String> chapter,
      Value<String> label,
      Value<int> rowid,
    });

class $$ProgressMarksTableFilterComposer
    extends Composer<_$ProgressDatabase, $ProgressMarksTable> {
  $$ProgressMarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get shelf => $composableBuilder(
    column: $table.shelf,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressMarksTableOrderingComposer
    extends Composer<_$ProgressDatabase, $ProgressMarksTable> {
  $$ProgressMarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get shelf => $composableBuilder(
    column: $table.shelf,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressMarksTableAnnotationComposer
    extends Composer<_$ProgressDatabase, $ProgressMarksTable> {
  $$ProgressMarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get shelf =>
      $composableBuilder(column: $table.shelf, builder: (column) => column);

  GeneratedColumn<String> get book =>
      $composableBuilder(column: $table.book, builder: (column) => column);

  GeneratedColumn<String> get chapter =>
      $composableBuilder(column: $table.chapter, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);
}

class $$ProgressMarksTableTableManager
    extends
        RootTableManager<
          _$ProgressDatabase,
          $ProgressMarksTable,
          ProgressMark,
          $$ProgressMarksTableFilterComposer,
          $$ProgressMarksTableOrderingComposer,
          $$ProgressMarksTableAnnotationComposer,
          $$ProgressMarksTableCreateCompanionBuilder,
          $$ProgressMarksTableUpdateCompanionBuilder,
          (
            ProgressMark,
            BaseReferences<
              _$ProgressDatabase,
              $ProgressMarksTable,
              ProgressMark
            >,
          ),
          ProgressMark,
          PrefetchHooks Function()
        > {
  $$ProgressMarksTableTableManager(
    _$ProgressDatabase db,
    $ProgressMarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressMarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressMarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressMarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> shelf = const Value.absent(),
                Value<String> book = const Value.absent(),
                Value<String> chapter = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressMarksCompanion(
                shelf: shelf,
                book: book,
                chapter: chapter,
                label: label,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String shelf,
                required String book,
                required String chapter,
                required String label,
                Value<int> rowid = const Value.absent(),
              }) => ProgressMarksCompanion.insert(
                shelf: shelf,
                book: book,
                chapter: chapter,
                label: label,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgressMarksTable, ProgressMark>(table),
                  BaseReferences<
                    _$ProgressDatabase,
                    $ProgressMarksTable,
                    ProgressMark
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgressMarksTableProcessedTableManager =
    ProcessedTableManager<
      _$ProgressDatabase,
      $ProgressMarksTable,
      ProgressMark,
      $$ProgressMarksTableFilterComposer,
      $$ProgressMarksTableOrderingComposer,
      $$ProgressMarksTableAnnotationComposer,
      $$ProgressMarksTableCreateCompanionBuilder,
      $$ProgressMarksTableUpdateCompanionBuilder,
      (
        ProgressMark,
        BaseReferences<_$ProgressDatabase, $ProgressMarksTable, ProgressMark>,
      ),
      ProgressMark,
      PrefetchHooks Function()
    >;
typedef $$WayChoicesTableCreateCompanionBuilder = WayChoicesCompanion Function({
  required String shelf,
  required String book,
  required String chapter,
  required int step,
  required String letter,
  Value<int> rowid,
});
typedef $$WayChoicesTableUpdateCompanionBuilder = WayChoicesCompanion Function({
  Value<String> shelf,
  Value<String> book,
  Value<String> chapter,
  Value<int> step,
  Value<String> letter,
  Value<int> rowid,
});

class $$WayChoicesTableFilterComposer
    extends Composer<_$ProgressDatabase, $WayChoicesTable> {
  $$WayChoicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get shelf => $composableBuilder(
    column: $table.shelf,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get letter => $composableBuilder(
    column: $table.letter,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WayChoicesTableOrderingComposer
    extends Composer<_$ProgressDatabase, $WayChoicesTable> {
  $$WayChoicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get shelf => $composableBuilder(
    column: $table.shelf,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get letter => $composableBuilder(
    column: $table.letter,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WayChoicesTableAnnotationComposer
    extends Composer<_$ProgressDatabase, $WayChoicesTable> {
  $$WayChoicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get shelf =>
      $composableBuilder(column: $table.shelf, builder: (column) => column);

  GeneratedColumn<String> get book =>
      $composableBuilder(column: $table.book, builder: (column) => column);

  GeneratedColumn<String> get chapter =>
      $composableBuilder(column: $table.chapter, builder: (column) => column);

  GeneratedColumn<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<String> get letter =>
      $composableBuilder(column: $table.letter, builder: (column) => column);
}

class $$WayChoicesTableTableManager
    extends
        RootTableManager<
          _$ProgressDatabase,
          $WayChoicesTable,
          WayChoice,
          $$WayChoicesTableFilterComposer,
          $$WayChoicesTableOrderingComposer,
          $$WayChoicesTableAnnotationComposer,
          $$WayChoicesTableCreateCompanionBuilder,
          $$WayChoicesTableUpdateCompanionBuilder,
          (
            WayChoice,
            BaseReferences<_$ProgressDatabase, $WayChoicesTable, WayChoice>,
          ),
          WayChoice,
          PrefetchHooks Function()
        > {
  $$WayChoicesTableTableManager(_$ProgressDatabase db, $WayChoicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WayChoicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WayChoicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WayChoicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> shelf = const Value.absent(),
                Value<String> book = const Value.absent(),
                Value<String> chapter = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<String> letter = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WayChoicesCompanion(
                shelf: shelf,
                book: book,
                chapter: chapter,
                step: step,
                letter: letter,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String shelf,
                required String book,
                required String chapter,
                required int step,
                required String letter,
                Value<int> rowid = const Value.absent(),
              }) => WayChoicesCompanion.insert(
                shelf: shelf,
                book: book,
                chapter: chapter,
                step: step,
                letter: letter,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WayChoicesTable, WayChoice>(table),
                  BaseReferences<
                    _$ProgressDatabase,
                    $WayChoicesTable,
                    WayChoice
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WayChoicesTableProcessedTableManager =
    ProcessedTableManager<
      _$ProgressDatabase,
      $WayChoicesTable,
      WayChoice,
      $$WayChoicesTableFilterComposer,
      $$WayChoicesTableOrderingComposer,
      $$WayChoicesTableAnnotationComposer,
      $$WayChoicesTableCreateCompanionBuilder,
      $$WayChoicesTableUpdateCompanionBuilder,
      (
        WayChoice,
        BaseReferences<_$ProgressDatabase, $WayChoicesTable, WayChoice>,
      ),
      WayChoice,
      PrefetchHooks Function()
    >;

class $ProgressDatabaseManager {
  final _$ProgressDatabase _db;
  $ProgressDatabaseManager(this._db);
  $$ProgressMarksTableTableManager get progressMarks =>
      $$ProgressMarksTableTableManager(_db, _db.progressMarks);
  $$WayChoicesTableTableManager get wayChoices =>
      $$WayChoicesTableTableManager(_db, _db.wayChoices);
}
