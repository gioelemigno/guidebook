import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';
import 'import_flow.dart';

/// Makes sure the bookshelves folder is chosen, asking once with a short
/// explanation. Returns false when the person did not choose one.
Future<bool> ensureBookshelvesFolder(BuildContext context) async {
  final s = AppScope.of(context);
  if (s.library.root != null) return true;
  await showNoticeDialog(
    context,
    title: 'Choose where your bookshelves live',
    message: 'Guidebook keeps bookshelves as normal folders. Pick Documents/Guidebook, or any other folder.',
  );
  if (!context.mounted) return false;
  final f = await s.folders.pickFolder(startAt: 'Documents/Guidebook');
  if (f == null) return false;
  await s.library.setRoot(f);
  return true;
}

/// First run (FORMAT.md section 11): asks for the bookshelves folder and copies
/// the built-in shelf once. Asked only once, so cancelling does not nag; the
/// Library then offers "Restore the Guidebook guide". Returns true when the
/// Library should reload.
Future<bool> firstRun(BuildContext context) async {
  final s = AppScope.of(context);
  if (s.registry.builtInDone) return false;
  if (!await ensureBookshelvesFolder(context)) {
    await s.registry.markBuiltInDone();
    return false;
  }
  return (await s.builtIn.installFirstRun()) != null;
}

/// "Restore the Guidebook guide": copies the shipped shelf again. If the
/// shelf is still there, only the handbook comes back, and when it clashes with
/// the one you have the dialog of FORMAT.md section 10 asks. Returns the shelf
/// to open, or null.
Future<ShelfRef?> restoreGuide(BuildContext context) async {
  final s = AppScope.of(context);
  if (!await ensureBookshelvesFolder(context) || !context.mounted) return null;
  await s.library.scan();
  if (!context.mounted) return null;
  final shelf = s.builtIn.existing;
  if (shelf == null) {
    final ref = await s.builtIn.install();
    s.progressChanged();
    return ref;
  }
  final files = await s.builtIn.restoreFiles();
  if (!context.mounted) return null;
  final name = await importFileMap(context, shelf, files);
  return name == null ? null : shelf;
}
