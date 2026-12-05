import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';
import 'import_dialogs.dart';

/// "Import" of "New book or handbook": pick an exported .zip, resolve name
/// clashes one by one, write the files, say what came in (FORMAT.md section
/// 10). Returns the name of the book or handbook to open, or null.
Future<String?> importBookOrHandbook(BuildContext context, ShelfRef ref) async {
  final s = AppScope.of(context);
  final file = await s.folders.pickFile();
  if (file == null || !context.mounted) return null;
  final FileMap files;
  try {
    files = FilePackage.unzip(await s.folders.readFile(file.uri));
  } catch (_) {
    if (!context.mounted) return null;
    await showNoticeDialog(context, title: "This file can't be imported", message: 'It is not a .zip exported from Guidebook, or it is damaged.');
    return null;
  }
  if (!context.mounted) return null;
  return importFileMap(context, ref, files, fallbackName: file.name);
}

/// The part every import shares: plan, ask about each clash, write, report.
/// Also used by "Restore the Guidebook guide". Returns the name to open.
Future<String?> importFileMap(BuildContext context, ShelfRef ref, FileMap files, {String? fallbackName}) async {
  final s = AppScope.of(context);
  final importer = s.importer(ref);
  final ImportPlan plan;
  try {
    plan = await importer.plan(files, fallbackName: fallbackName);
  } on ImportProblem catch (e) {
    if (!context.mounted) return null;
    await showNoticeDialog(context, title: "This file can't be imported", message: e.message);
    return null;
  }
  final choices = <String, ClashChoice>{};
  for (final i in plan.clashes) {
    if (!context.mounted) return null;
    final c = await showClashDialog(context, item: i, shelfName: ref.name);
    if (c == null) return null; // Cancel: nothing was written
    choices[i.name] = c;
  }
  final ImportReport report;
  try {
    report = await importer.apply(plan, choices);
  } on FormatProblem catch (e) {
    if (context.mounted) await showNoticeDialog(context, title: "This file can't be imported", message: '${e.file}: ${e.message}');
    return null;
  }
  s.progressChanged();
  if (!context.mounted) return report.added.firstOrNull?.name;
  if (report.added.isEmpty) {
    await showNoticeDialog(context, title: 'Nothing was imported', message: 'Everything in the file is already in ${ref.name}.');
    return null;
  }
  final main = report.added.firstWhere((a) => !a.handbook, orElse: () => report.added.first);
  final others = [for (final a in report.added) if (a != main) a];
  final open = await showImportedDialog(
    context,
    summary: (bold) => TextSpan(children: [
      TextSpan(text: main.name, style: bold),
      TextSpan(text: ' was added to ${ref.name}. ${main.chapters} ${main.chapters == 1 ? 'chapter' : 'chapters'} came in.'),
    ]),
    notes: [
      if (others.isNotEmpty)
        (bold) => TextSpan(children: [
              TextSpan(text: others.length == 1 && others.first.handbook ? 'The handbook ' : 'Also added: '),
              TextSpan(text: others.map((a) => a.name).join(', '), style: bold),
              TextSpan(text: others.length == 1 && others.first.handbook ? ' came in with it.' : '.'),
            ]),
      for (final n in report.skipped)
        (bold) => TextSpan(children: [
              const TextSpan(text: 'The handbook '),
              TextSpan(text: n, style: bold),
              const TextSpan(text: ' was skipped because it is already in this bookshelf.'),
            ]),
      for (final r in report.renamed.where((r) => r.$1 != main.name && r.$2 != main.name))
        (bold) => TextSpan(children: [
              TextSpan(text: r.$1, style: bold),
              const TextSpan(text: ' was added as '),
              TextSpan(text: r.$2, style: bold),
              const TextSpan(text: '.'),
            ]),
    ],
  );
  return open ? main.name : null;
}
