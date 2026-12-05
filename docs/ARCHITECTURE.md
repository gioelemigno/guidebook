# Guidebook: code architecture

Flutter app (Android, dark theme only). Guides are plain Markdown folders;
the app is a reader/editor on top of them. The **storage format is decided in
`FORMAT.md`** (design hand-off) and wins over everything here; the UI is
specified by the boards in the hand-off (`DESIGN_BRIEF.md`, `HANDOVER.md`).

## Layers and the one rule

```
lib/
  main.dart            start-up: system bars, AppServices.open(), runApp
  app/                 app shell: GuidebookApp (MaterialApp), services.dart (wiring),
                       media_picker.dart (gallery and camera, JPEG conversion)
  core/                design system, no knowledge of guides
    theme/             tokens.dart (colours, accents, text styles), app_theme.dart
    widgets/           shared widgets: top bars, Save pill, dashed add button,
                       chips, radio card, nav row, dialogs (`showConfirmDialog`: red
                       for deletes, `soft:` accent tint for reversible ones such as
                       Reset progress), bottom sheet
  features/            one folder per area of screens
    common/            shared by features: Loader (loading/error states), file-error
                       window, breadcrumb, section header, ShelfLook (shelf type ->
                       accent + icon), ShelfCtx (repo + shelf name + type), MarkdownView
                       (text of comments, code blocks with copy), open_link.dart
                       (what a tap on a link or reference opens), comingSoon()
    library/           Library screen, shelf cards, spines drawing
    settings/          App settings
    shelf/             Shelf screen (books and handbooks) + shelf_data.dart (loader)
    book/              Book screen, Edit details, book_data.dart (chapter rows, progress)
    handbook/          Handbook screen, Handbook chapter screen, Linked from rows
    chapter/           Chapter screen (progress, steps, ways, Reset progress button),
                       Choose one screen
    viewer/            Step viewer (title, media, step fields, text, References),
                       References sheet, media_widgets.dart (photos
                       with zoom, inline video, media cache)
    types/             Shelf types list, shelf type editor, new type form, field,
                       step-field and standard-chapter editors (see "Shelf types" below)
    edit/              Edit chapter, step/substep editor, Step fields window, step type,
                       link picker, drawing on photos (see "Editing" below)
  data/                everything about guides and files. NO Flutter UI imports.
    data.dart          the public surface (features import only this)
    types/             TypeStore (global shelf types: memory / files in the app
                       folder), TypeLibrary (list, create, save, delete, usedBy,
                       updateShelves), default_types.dart (the three starting types)
    drawings/          DrawingStore: private storage of the original photo and the
                       strokes of a drawing (app folder, never the shelf)
    model/             plain immutable classes: Chapter, Step, Substep, MediaRef,
                       BookMeta, BookSummary, ShelfType, FieldDef, StepFieldDef,
                       StandardChapter (`Step.fields` / `Substep.fields` hold the
                       filled step fields)
    format/            pure Dart: text <-> model, and the rules of FORMAT.md
    storage/           where bytes live (interface + 3 implementations)
    folders/           which folders the app may use: FolderAccess (system picker,
                       SAF impl), ShelfRegistry (remembered shelves, SharedPreferences),
                       LibraryService (scan root + opened shelves -> ShelfSummary)
    repository/        ShelfRepository: every operation on one shelf
    progress/          where the reader is (SQLite on the phone, never in the folder)
    index/             fast summaries rebuilt from the files
```

**Dependency rule: `features -> core, data`, `app -> everything`,
`data` imports nothing above it and no Flutter widgets, `core` imports only
Flutter.** This is why `data/` is tested with plain `flutter test` and no
device.

## data/format: the Markdown rules

| File | What it does | FORMAT.md |
|---|---|---|
| `chapter_codec.dart` | chapter text <-> `Chapter` (steps, ways, substeps, media lines, the `Field \| Value` table of step fields). Lossless: unnumbered `##`, `####`, callouts, code fences stay in the step text as written | 4, 13 |
| `chapter_ops.dart` | pure edits (add/remove/move step, add way, substeps) + `renumber` + `diff` (old -> new headings and labels) | 4 |
| `front_matter.dart` | front matter kept as raw key blocks; only the keys we set are rewritten; broken YAML -> `FormatProblem` with line | 3, 13 |
| `book_codec.dart` | `_book.md` (`handbook`, `chapters`, `cover`, `details`) | 3 |
| `type_codec.dart` | `.guidebook/type.yaml` (also the export file) | 6 |
| `names.dart` | forbidden characters, 80 chars, "Already used", "Name (2)" | 2 |
| `links.dart` | scan Markdown links (skips code and images), rewrite targets | 5 |
| `paths.dart` | shelf-relative path helpers and `%20` encoding | 5 |
| `format_problem.dart` | the exception behind the "broken file" window | 13 |

Canonical output: UTF-8, `\n`, blank line before every `##`, `###` right after
the step text (as in the FORMAT.md example). Files are only written when the
user edits them.

`chapters_block.dart` keeps the `## Chapters` list of links in the text of
`_book.md` (written from `chapters:`, never part of the introduction);
`BookCodec` applies it on every write.

## data/storage: where files are

`ShelfStorage` is a small interface (exists, list, read/write bytes, create,
delete, move; paths relative to the shelf root, `/`-separated).

- `SafStorage` : Android folder grant (saf_util + saf_stream). Used in the app.
  Any platform failure becomes `StorageUnavailable` -> "Folder not found".
- `IoStorage` : a `dart:io` folder (atomic write by temp file + rename).
- `MemoryStorage` : tests.

To support a new place for shelves, add one more implementation; nothing
else changes.

## data/repository: `ShelfRepository`

One instance per shelf folder. Screens call it; it keeps the FORMAT.md rules:
validate names, never write a file it failed to parse, keep unknown content,
and on **rename / renumber / retitle** rewrite the links of the whole shelf
and move the progress marks. Main methods: `loadType/saveType`, `listBooks`,
`loadBookMeta/saveBookMeta`, `createBook`, `renameBook`, `deleteBook`,
`chapterNames`, `loadChapter`, `saveChapter(before:)`, `createChapter`,
`renameChapter`, `deleteChapter`, `reorderChapters`, `addMedia`, `replaceMedia`,
`references`, `resolveLink`, `linkedFrom`, `reconcileProgress`,
`resetChapterProgress` (clears the done marks and chosen ways of one chapter),
`renameStepFields` (renames step field rows in every chapter of the shelf).

Editing a chapter in a screen: `before = loadChapter` -> `after =
ChapterOps.xxx(before)` -> `saveChapter(after, before: before)`. Steps carry an
in-memory `id` so the repository can tell which step became which.

## data/folders: finding the shelves

- The user grants the *bookshelves folder* once (`Documents/Guidebook`, Settings >
  Storage) and may open other folders in place ("Open a bookshelf folder").
- `LibraryService.scan()` adds every subfolder of the root to the `ShelfRegistry`.
  A shelf keeps a stable `id` (progress and index are stored under it) and a
  current `uri`. If its folder disappears it stays in the registry and the
  Library shows "Folder not found" with "Choose the folder again" (`relink`
  keeps the id, so progress follows). Nothing is ever deleted.
- `ShelfSummary` (status ok / missing / broken, type, books) is what a Library
  card needs. `FolderAccess` is an interface: `SafFolderAccess` on Android, a
  fake in tests.

## data/progress and data/index

- `ProgressStore` (interface) with `DriftProgressStore` (SQLite, table
  `ProgressMarks`, generated file `progress_database.g.dart`) and
  `MemoryProgressStore`. Key: shelf, book, chapter, label (`2a.1`). A second
  table, `WayChoices`, keeps the way the reader chose for a step with ways
  (step 2 -> `a`); it follows renames and renumbering like the marks do.
  Schema version 2 (migration creates the table).
- `chapter_follow.dart` is the pure logic of following a chapter: `ChapterFollow`
  (marks + choices + chapter -> groups, done count, next step, pages of a step),
  `StepPage` (one screen of the viewer) and `StepFacts` (row subtitles).
  A step is done when it is marked or all its substeps are; a step with ways
  is done through the chosen way only.
- When progress changes, the UI calls `AppServices.progressChanged()`; lists
  that show progress give `Loader(refresh: services.progressRevision)` and
  reload by themselves, even while a viewer is open on top.
- `ShelfIndexer` builds a JSON summary (books, chapters, step labels) with a
  fingerprint of the files; cached by `FileIndexCache` in app-private storage;
  safe to delete. Thumbnails and video lengths will be added here.

## Wiring (app/services.dart)

`AppServices.open()` runs once in `main()` (database, index cache).
`AppScope.of(context).repository(shelfRef)` returns a `ShelfRepository` for a
shelf; `AppScope.of(context).library` is the `LibraryService`; `.settings` is
the `SettingsStore` (text size). Screens do not create storages or databases.
Tests build `AppServices(...)` directly with memory/fake parts (see
`test/features/browse_test.dart`).

Screen pattern: a screen is a `StatelessWidget` that wraps its body in
`Loader<T>(load: ..., builder: ...)`. `Loader` shows a spinner, handles
`StorageUnavailable` ("Folder not found") and opens the file-error window on a
`FormatProblem` (then leaves the screen). The data for a screen is built by a
plain function in a `*_data.dart` file next to it (for example `loadBookData`),
so screens contain layout only. Pages for a shelf type are wrapped in
`ShelfLook.scope(...)` so `context.accent` is that type's colour.

Placeholders: controls that belong to a later milestone call
`comingSoon(context, 'Name')` (a snackbar) so no button is dead and each one is
easy to find with a search for `comingSoon`.
No state-management package: screens load with `Loader` and refresh through
`progressRevision`; if that stops being enough, add one in `features/` and
keep `data/` unchanged.

## Following a guide (M4)

- Chapter screen -> Viewer (one `StepPage` per screen) -> References sheet ->
  Handbook / Handbook chapter / Chapter / Viewer. `open_link.dart` is the only
  place that decides what a link opens: web links go to the browser
  (`url_launcher`), links inside the shelf are resolved by
  `ShelfRepository.resolveLink` into a `Reference` (handbook, chapter, step,
  or missing) and opened accordingly.
- Photos are read through `MediaCache` (memory, 48 MB) from the shelf's
  `media/`; zoom is a full-screen `InteractiveViewer`. A video is copied to the
  app's cache folder once (`VideoFiles`, never into the shelf) and played with
  `video_player`; tests replace `videoControllerFactory`.
- Viewer page order (`_PageBody`): step label (with "Way x of y" and Switch) and
  title, then `MediaSlot`, then the filled step fields (`_FieldsBlock`, ordered as in
  the shelf type, a number gets its unit), then the comment card and the References
  row. The page scrolls; the picture keeps its size.
- **Reset progress.** The restart icon left of the pencil in `ChapterScreen` is
  enabled when something is done or a way is chosen (`_canReset`); it asks "Reset
  progress?" (`showConfirmDialog(soft: true)`), then
  `ShelfRepository.resetChapterProgress`, `AppServices.progressChanged()` and a
  reload. Handbook chapters have no such button. The shelf folder is not touched.
- Nothing the reader does while following is written into the shelf folder; a
  test compares every file before and after.

## Editing (M5)

Folder `features/edit/`:

- `edit_session.dart` `ChapterEditSession`: the chapter being edited, in memory.
  The screen that **owns** the session (Edit chapter, or the step editor when
  opened from the viewer) calls `commit()` (writes the file through
  `ShelfRepository.saveChapter`, which moves `#anchor` links and progress marks
  and removes media only deleted steps used) or `cancel()` (removes media that
  were copied in and never used). Screens below it only change the session.
- `edit_chapter_screen.dart` -> `node_editor_screen.dart` (one screen for a step
  or a substep; a step also lists its substeps) -> `step_ways_screen.dart`
  (single step / ways), `link_picker_screen.dart`, `drawing/annotate_screen.dart`,
  `step_fields_screen.dart` (the "Fields" row and the full-screen "Step fields"
  window; shown only when the shelf type has step fields for this chapter).
- Pieces: `media_section.dart` (thumbnails, Gallery/Camera, large-video check),
  `comment_editor.dart` (Markdown buttons, References summary),
  `large_video_dialog.dart`, `form_widgets.dart` (labels, inputs, drag list and
  rows), `edit_outcome.dart` (what a screen tells the one that opened it).
- Pure edit rules (renumber, add/remove/move a step or substep, add a way, keep
  one way) live in `data/format/chapter_ops.dart`; screens never renumber by hand.
- Drawing: strokes are stored as fractions of the picture (`drawing/strokes.dart`)
  so they fit any size. Save paints them onto the original at full size and
  replaces the media file (`ShelfRepository.replaceMedia`); the original and the
  strokes go to `DrawingStore` in the app's private folder (FORMAT.md section 8).
  With no strokes left the original goes back into the shelf.
- Gallery and camera go through `app/media_picker.dart` (`MediaPicker`); tests
  use `FakeMediaPicker`. Photos that are not JPEG or PNG are converted to JPEG;
  only MP4 videos are accepted; longer than 2 minutes or over 100 MB asks
  first.

## Shelf types (M6)

- **Where they live.** The global types are kept by `TypeStore` (`FileTypeStore`
  writes one `<name>.type.yaml` per type, same format as FORMAT.md section 6, plus
  `_order.txt` and a `_seeded` marker, in the app's private `types/` folder). The first
  `TypeLibrary.list()` writes the three starting types (`default_types.dart`).
  `AppServices.types` is the one `TypeLibrary`.
- **Shelf copy.** A shelf keeps its own `.guidebook/type.yaml`; it is matched to a
  global type by `name`. Saving a global type never touches shelves.
  `TypeLibrary.updateShelves(type)` writes the type into each shelf that uses it
  (`ShelfRepository.saveType`) and returns the count; book details are not touched.
  The only book files it rewrites are chapters with step fields the person renamed in
  the type (see "Step fields").
- **Screens** (`features/types/`): `ShelfTypesScreen` (list), `ShelfTypeScreen`
  (editor: every change is saved to the global type at once; on leaving, if shelves use
  it, "Update N bookshelves?" runs `updateShelves`), `TypeFormScreen` (new or copy, nothing
  exists until Save), `FieldEditorScreen` and `ChapterTypeEditorScreen` (pop an
  `ItemResult`; the owner puts it in its list). `FieldsSection` / `ChaptersSection`
  (`type_sections.dart`) are the two lists shared by the editor and the form.
- **Step fields.** `ShelfType.stepFields` (`StepFieldDef`: name, description, type,
  options, unit, `chapters` = standard chapters it is limited to, empty = all chapters;
  custom chapters only get the "all" ones, `stepFieldsFor(chapter)`). The editor is
  `FieldEditorScreen.step` (Unit for numbers, "Used in"; all chapters picked is stored as
  all), the list is `StepFieldsSection`. In a book they are stored per step/substep as a
  `| Field | Value |` table between the media lines and the comment (`Step.fields`,
  `Substep.fields`; only filled ones). The editors' "Fields" row (`FieldsRow`) opens
  `StepFieldsScreen`; the viewer shows the filled ones between picture and text. Rows
  the type does not know are kept and shown read-only. Renaming a field in the type
  renames the rows in books when the person confirms "Update N bookshelves?"
  (`ShelfTypeScreen` collects old -> new, `TypeLibrary.updateShelves(renamedStepFields:)`
  -> `ShelfRepository.renameStepFields` -> `ChapterOps.renameStepFields`; only chapters that
  have such rows are written).
- **Reset progress.** `ShelfRepository.resetChapterProgress` (done marks and chosen ways
  of one chapter, via `ProgressStore.deleteChapter`); the button is in `ChapterScreen`.

## Create, import, export (M7)

**`data/transfer/`** (no Flutter UI; exported by `data.dart`)

| File | What it does |
|---|---|
| `file_map.dart` | `FileMap` (path → bytes) and `FilePackage`: zip, unzip (ignores `__MACOSX`, `.DS_Store`, unsafe paths), write a map into a folder. |
| `exporter.dart` | `ExportRequest` (shelf / book / chapter, with or without linked handbooks), `preview` (counts for the Export screen) and `build` (the files). A chapter export gets its own `_book.md`, only the media it uses, and the handbooks its steps link to. |
| `importer.dart` | `plan` reads a `FileMap` and finds clashes; `apply` writes it with the chosen `ClashChoice` per item (keep both renames and rewrites links, use existing skips, replace deletes the old book with its progress). Defaults: book keep both, handbook use existing (FORMAT.md section 10). |
| `shelf_opener.dart` | Opening a folder as a shelf: `inspect` reads its `.guidebook/type.yaml`, `open` applies the type rules (same name and content: use it; same name, other content: added as `Name (2)`; none: the type the user chose is written). |

Creating: `LibraryService.createShelf`, `ShelfRepository.createBook(…)`,
`createChapter`. Names are always checked with `Names.validate`.

**`features/create/`** New shelf, book, handbook, chapter and the shelf-type
picker; `add_flows.dart` holds the flows that screens call
(`addBookOrHandbook`, `addChapter`). **`features/transfer/`** the import and
open-folder flows with their dialogs. **`features/export/`** the Export screen
and the tree preview.

**Platform seam.** `FolderAccess` gained `createFolder`, `pickFile` and
`readFile`; the Android versions are in `saf_folder_access.dart`. Files are
written with `storageFactory(folderUri).writeBytes`. `archive` does the zip.

## Built-in shelf (M8)

The shelf "Application software" (type Software, handbook "Guidebook") is
shipped as ordinary files in `assets/builtin/guide/` (`type.yaml` becomes
`.guidebook/type.yaml`; `Guidebook/` holds `_book.md` and the four chapters).
Edit the Markdown there to change the guide; nothing else needs to change.

- `data/builtin/builtin_guide.dart`: `GuideSource` (where the files come from),
  `BuiltInGuide.installFirstRun/install/restoreFiles`. It never overwrites a
  folder that already exists.
- `app/asset_guide_source.dart`: the Flutter asset implementation; tests use
  `test/helpers/disk_guide.dart`.
- `features/transfer/guide_flows.dart`: `firstRun` (asks for the bookshelves
  folder once, copies the shelf once; `ShelfRegistry.builtInDone` remembers it),
  and `restoreGuide` ("Restore the Guidebook guide": shelf missing, copy it;
  shelf there, import only the handbook with the clash dialog of FORMAT.md 10).
- `features/transfer/import_flow.dart`: `importFileMap` is the shared part of
  every import (plan, clashes, write, report).

## Deleting (M8 fix)

`features/common/delete_flows.dart` holds the two confirm flows
(`deleteBookFlow`, `deleteShelfFlow`); the small red trash icon on the Shelf,
Book and Handbook screens calls them. A book: `ShelfRepository.deleteBook`
(folder, progress, drawings). A shelf: `AppServices.deleteShelf`
(`LibraryService.deleteShelf` removes the folder through
`FolderAccess.deleteFolder` and the registry entry, then progress and drawings).
The built-in shelf is deletable like any other; Restore brings it back.

## Adding things

- **A new screen:** create `features/<area>/<screen>.dart`, build it from
  `core/widgets`, use colours only through `core/theme/tokens.dart`
  (`context.accent` for the shelf type accent), get data through `data.dart`.
- **A new file rule:** add it in `data/format/` with a test in
  `test/data/format_test.dart`; call it from `ShelfRepository`.
- **Changing the database:** edit `progress_database.dart`, bump
  `schemaVersion` with a migration, run codegen (below).

## Build, test, codegen

See `BUILD.md` (image tag `3.47.9-common-v2026.11`, proxy, keystore). Short version
(builder repo wrapper): `./dev.sh analyze` must say "No issues found!",
`./dev.sh test` must pass, `./dev.sh codegen` after changing Drift tables,
`./run.sh` for the APK. Golden images (`test/goldens/*.png`) are regenerated with
`./dev.sh flutter test --update-goldens` only after looking at the diffs the failed
run leaves in `test/features/failures/` (delete that folder afterwards).

## Tests (`test/`)

- `data/fixtures.dart`: the FORMAT.md examples as ready shelves (ESP32 with ways
  2a/2b, handbook Install Arduino IDE, watch ETA 2824-2).
- `data/format_test.dart` codecs (chapters, the step fields table, `type.yaml` with
  `step_fields`), names, links, renumbering. `chapters_block_test.dart` the
  `## Chapters` list of `_book.md`; `examples_test.dart` the files in `examples/`.
- `data/repository_test.dart` reading, broken files (not changed), renames with
  link and progress follow-up, step field renames across a shelf, media cleanup,
  references, index, a real folder.
- `data/progress_test.dart` same behaviour for memory and SQLite stores (marks,
  chosen ways, delete a chapter's progress).
- `data/follow_test.dart` ChapterFollow, links, Markdown blocks.
  `edit_data_test.dart` edit rules, drawing store, link targets.
  `transfer_test.dart` export, import, clashes. `builtin_test.dart` the built-in
  guide. `saf_storage_test.dart` the folder cache of `SafStorage` with a fake.
- `core/widgets_test.dart` shared widgets.
- `features/browse_test.dart` Library, shelf, book, handbook, details edit,
  broken file, folder not found, settings (fake folder access + memory shelves).
- `features/follow_test.dart` walks a chapter in the app (ways, References,
  handbooks, code copy), checks that the shelf folder is unchanged, and Reset
  progress (greyed, confirm, cleared).
- `features/edit_test.dart` edits in the app and checks the files (rename, retitle,
  add/delete step, ways, substeps, media, large video, link picker, delete chapter);
  `annotate_test.dart` draws on a real picture.
- `features/types_test.dart` shelf types in the app and in `TypeLibrary` (create,
  edit, reorder, delete, duplicate, "Update N bookshelves?" and the `type.yaml` copy).
- `features/create_test.dart`, `delete_test.dart`, `builtin_ui_test.dart` the create,
  delete and first-run flows.
- Screenshots (goldens) in `test/goldens/` at 390x844 to compare with the design
  PNGs: `golden_test.dart` (browse), `follow_golden_test.dart`, `edit_golden_test.dart`,
  `types_golden_test.dart`, `create_golden_test.dart`. `helpers/load_fonts.dart` loads the
  real fonts for tests (needed for layout; icons need `FLUTTER_ROOT`, set in the
  builder image).
- Not yet covered by a test: the step fields screens (the "Fields" row, the "Step
  fields" window, the viewer block, the step field editor and its "Used in") and the
  rename prompt text. The codecs, the rename and the reset have tests.

## Not covered by tests (needs a device)

`SafStorage` (its folder cache is tested with a fake), `SafFolderAccess` (including folder creation, the file picker and writing exports), the system pickers, video playback and pinch zoom. They are thin wrappers over the
`ShelfStorage` interface; check them on a phone.
