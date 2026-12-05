import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';
import '../create/pick_shelf_type_screen.dart';
import 'import_dialogs.dart';

/// "Open a bookshelf folder" (FORMAT.md section 10), from the Library and from
/// App settings: pick the folder, choose a shelf type when it has none, open it
/// where it is, then say what came in. Returns the shelf when the person
/// pressed Open in the dialog; null when they cancelled or only closed it.
Future<ShelfRef?> openBookshelfFolder(BuildContext context) async {
  final s = AppScope.of(context);
  final f = await s.folders.pickFolder(startAt: 'Documents/Guidebook');
  if (f == null || !context.mounted) return null;
  final FolderInspection found;
  try {
    found = await s.opener.inspect(f);
  } on FormatProblem catch (e) {
    if (!context.mounted) return null;
    await showNoticeDialog(context, title: "This folder can't be opened", message: '${e.file}: ${e.message}');
    return null;
  }
  if (!context.mounted) return null;
  ShelfType? chosen;
  if (found.type == null) {
    final p = await Navigator.of(context).push<PickedType>(MaterialPageRoute(builder: (_) => PickShelfTypeScreen(folder: f)));
    if (p == null || !context.mounted) return null;
    chosen = p.type;
  }
  final r = await s.opener.open(found, chosen: chosen);
  if (!context.mounted) return r.ref;
  final books = _count(r.books, 'book'), handbooks = _count(r.handbooks, 'handbook');
  final came = r.books + r.handbooks == 0
      ? 'It has no books yet.'
      : '${[if (r.books > 0) books, if (r.handbooks > 0) handbooks].join(' and ')} came in.';
  final t = r.typeAdded;
  final open = await showImportedDialog(
    context,
    summary: (bold) => TextSpan(children: [
      TextSpan(text: r.ref.name, style: bold),
      TextSpan(text: ' was added to your library. $came'),
    ]),
    notes: [
      if (t != null)
        (bold) => TextSpan(children: [
              const TextSpan(text: 'The shelf type '),
              TextSpan(text: t.type.name, style: bold),
              TextSpan(
                  text: t.outcome == TypeOutcome.addedRenamed
                      ? ' was added to Shelf types, because yours has the same name with other fields.'
                      : ' was added to Shelf types.'),
            ]),
    ],
  );
  return open ? r.ref : null;
}

String _count(int n, String noun) => '$n ${n == 1 ? noun : '${noun}s'}';
