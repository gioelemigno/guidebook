# Guidebook

An Android app (Flutter) to read, create, edit, import and export step-by-step
guides. A guide is a plain Markdown folder, so the files open unchanged in
Obsidian. Dark theme only.

## What it does

- **Library, bookshelves, books, chapters, steps.** A bookshelf is a real folder
  on the phone; a book is a folder in it; a chapter is a Markdown file; a step is
  a `##` heading (with `###` substeps). A step can have ways (2a / 2b): the reader
  picks one.
- **Handbooks.** Generic material shared by every book on a shelf, linked from
  steps with ordinary Markdown links.
- **Shelf types.** Templates shared by bookshelves: book details, standard
  chapters, **step fields** (extra facts a step can fill in, for example a tool or
  a torque, optionally limited to some chapters), colour and icon.
- **Following a guide.** The step viewer shows the title, then the photo or video,
  then the step's fields, then the text and References. Progress (done steps,
  chosen ways) is kept in the app and can be reset per chapter; it is never written
  into the bookshelf folder.
- **Editing.** Photos and videos, drawing on photos, links to handbooks, chapters
  and steps, renumbering that keeps links and progress.
- **Import and export** of a bookshelf, book or chapter as a zip.
- A built-in bookshelf, "Application software", documents the app itself.

## Where things are

| | |
|---|---|
| `docs/ARCHITECTURE.md` | code structure, layers, how each area works, tests |
| `BUILD.md` | how to analyze, test and build the APK |
| `lib/` | the app (`core`, `data`, `features`, `app`) |
| `test/` | unit, widget and golden tests |
| `assets/builtin/guide/` | the Markdown of the built-in guide |
| `examples/` | example bookshelves as the app writes them |

The storage format (`FORMAT.md`) and the screen designs (`DESIGN_BRIEF.md`,
`HANDOVER.md`, the Design canvas) are in the design hand-off, not in this folder.
The format wins over everything written here.

## Rules that shape the code

- Fixed vocabulary: Library, Bookshelf, Book, Chapter, Step, Substep, Handbook,
  Shelf type; ways are 2a / 2b.
- Tap opens; long press only reorders. Delete is a small red trash icon and a
  centred confirm dialog. Sheets only in four places.
- Colours and fonts only through `lib/core/theme/tokens.dart`.
- No state-management package: `Loader<T>` and `AppScope.of(context)`.
- `lib/data/` has no Flutter UI imports.
- Markdown stays valid in Obsidian: standard relative links, no wiki links.
