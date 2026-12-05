import 'dart:convert';
import 'dart:typed_data';

import '../format/book_codec.dart';
import '../format/format_problem.dart';
import '../format/links.dart';
import '../format/names.dart';
import '../format/paths.dart';
import '../repository/shelf_repository.dart';
import 'file_map.dart';

/// What to do with an imported book or handbook whose name is already used
/// (FORMAT.md section 10).
enum ClashChoice {
  /// Book default: the imported one gets a new name (`ESP32 (2)`).
  keepBoth,

  /// Handbook default: the imported copy is skipped.
  useExisting,

  /// Deletes the current one (and the progress in it) and puts the new one in its place.
  replace,
}

/// One book or handbook found in an imported file.
class ImportItem {
  ImportItem({required this.name, required this.handbook, required this.chapters, required this.clash});
  final String name;
  final bool handbook;
  final int chapters;

  /// A book or handbook with this name is already on the shelf.
  final bool clash;

  ClashChoice get defaultChoice => handbook ? ClashChoice.useExisting : ClashChoice.keepBoth;
}

/// An imported file looked at before anything is written.
class ImportPlan {
  ImportPlan._(this.files, this.items);
  final FileMap files;
  final List<ImportItem> items;

  List<ImportItem> get clashes => [for (final i in items) if (i.clash) i];
}

/// What the "Imported" dialog says.
class ImportReport {
  ImportReport({required this.added, required this.skipped, required this.renamed, required this.replaced});

  /// Final names and kinds of what came in, in file order.
  final List<({String name, bool handbook, int chapters})> added;

  /// Handbooks not imported because the shelf already has one.
  final List<String> skipped;

  /// Items that got a new name: (name in the file, name on the shelf).
  final List<(String, String)> renamed;

  /// Names of books or handbooks that were deleted and replaced.
  final List<String> replaced;
}

/// The imported file has nothing to import.
class ImportProblem implements Exception {
  ImportProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Imports a book, a handbook, or several of them (an exported book with its
/// linked handbooks) into a shelf. Nothing is ever overwritten silently: a
/// name that exists is resolved by a [ClashChoice].
class Importer {
  Importer(this.repo);
  final ShelfRepository repo;

  /// [fallbackName] names the book when the files sit at the top level of the
  /// zip (the zip is then the book folder itself), usually the zip's name.
  Future<ImportPlan> plan(FileMap files, {String? fallbackName}) async {
    var map = files;
    if (map.containsKey(ShelfRepository.bookFile)) {
      final name = (fallbackName ?? 'Imported book').replaceAll(RegExp(r'\.zip$', caseSensitive: false), '');
      map = {for (final e in map.entries) if (!e.key.startsWith('.guidebook/')) '$name/${e.key}': e.value};
    }
    final folders = <String, List<String>>{};
    for (final f in map.keys) {
      final parts = P.split(f);
      if (parts.length < 2 || parts.first.startsWith('.')) continue;
      folders.putIfAbsent(parts.first, () => []).add(f);
    }
    final existing = {for (final b in await repo.listBooks()) b.name.toLowerCase()};
    final items = <ImportItem>[];
    for (final e in folders.entries) {
      final book = e.key;
      final bookFile = P.join(book, ShelfRepository.bookFile);
      final chapterFiles = [for (final f in e.value) if (P.split(f).length == 2 && f.endsWith('.md') && f != bookFile) f];
      if (!map.containsKey(bookFile) && chapterFiles.isEmpty) continue;
      final problem = Names.validate(book);
      if (problem != null) throw ImportProblem('The name “$book” can\'t be used: ${problem.message}');
      var handbook = false;
      if (map.containsKey(bookFile)) {
        try {
          handbook = BookCodec.parse(_text(map[bookFile]!), file: bookFile).handbook;
        } on FormatProblem catch (e) {
          throw ImportProblem('${e.file}: ${e.message}');
        }
      }
      items.add(ImportItem(name: book, handbook: handbook, chapters: chapterFiles.length, clash: existing.contains(book.toLowerCase())));
    }
    if (items.isEmpty) {
      throw ImportProblem('This file has no book or handbook in it.');
    }
    // Books first, then handbooks, as the shelf lists them.
    return ImportPlan._(map, items);
  }

  /// Writes the plan. [choices] has an entry for each item that clashes; a
  /// missing entry means the item's default.
  Future<ImportReport> apply(ImportPlan plan, Map<String, ClashChoice> choices) async {
    final taken = {for (final b in await repo.listBooks()) b.name};
    final target = <String, String?>{}; // name in the file -> name on the shelf (null = skipped)
    final added = <({String name, bool handbook, int chapters})>[];
    final skipped = <String>[], renamed = <(String, String)>[], replaced = <String>[];

    for (final i in plan.items) {
      final choice = i.clash ? (choices[i.name] ?? i.defaultChoice) : null;
      if (choice == ClashChoice.useExisting && i.handbook) {
        target[i.name] = null;
        skipped.add(i.name);
      } else if (choice == ClashChoice.keepBoth || (choice == ClashChoice.useExisting)) {
        final n = Names.uniqueName(i.name, taken);
        taken.add(n);
        target[i.name] = n;
        renamed.add((i.name, n));
      } else {
        target[i.name] = i.name;
        if (choice == ClashChoice.replace) replaced.add(i.name);
      }
    }

    for (final i in plan.items) {
      final to = target[i.name];
      if (to == null) continue;
      if (to == i.name && i.clash) await repo.deleteBook(i.name); // replace
      for (final e in plan.files.entries) {
        if (P.split(e.key).first != i.name) continue;
        final rest = e.key.substring(i.name.length + 1);
        final path = P.join(to, rest);
        var data = e.value;
        if (e.key.endsWith('.md')) {
          final text = _text(data);
          final out = LinkScanner.rewrite(text, fromFileOld: e.key, fromFileNew: path, retarget: (p, anchor) {
            final first = P.split(p).first;
            final n = target[first];
            if (n == null || n == first || !target.containsKey(first)) return null;
            return (n + p.substring(first.length), anchor);
          });
          if (out != text) data = _bytes(out);
        }
        await repo.storage.writeBytes(path, data);
      }
      added.add((name: to, handbook: i.handbook, chapters: i.chapters));
    }
    return ImportReport(added: added, skipped: skipped, renamed: renamed, replaced: replaced);
  }

  static String _text(List<int> b) => utf8.decode(b);
  static Uint8List _bytes(String s) => Uint8List.fromList(utf8.encode(s));
}
