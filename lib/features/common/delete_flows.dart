import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';

/// Delete a book or handbook after a centred confirmation (small red trash,
/// Cancel / Delete). Returns true when it was deleted.
Future<bool> deleteBookFlow(
  BuildContext context, {
  required ShelfRepository repo,
  required String book,
  required bool handbook,
  int linkedSteps = 0,
}) async {
  final String message;
  if (handbook) {
    message = linkedSteps == 0
        ? "$book and its chapters are deleted from the bookshelf. This can't be undone."
        : "$book and its chapters are deleted. $linkedSteps ${linkedSteps == 1 ? 'step links' : 'steps link'} to it and will no longer open it. This can't be undone.";
  } else {
    message = "$book, its photos and videos, and your progress in it are deleted. This can't be undone.";
  }
  final ok = await showConfirmDialog(context, title: 'Delete $book?', message: message);
  if (!ok) return false;
  await repo.deleteBook(book);
  if (context.mounted) AppScope.of(context).progressChanged();
  return true;
}

/// Delete a whole bookshelf: its folder and everything in it, on the phone.
/// Returns true when it was deleted.
Future<bool> deleteShelfFlow(BuildContext context, {required ShelfRef ref, required int books, required int handbooks}) async {
  final what = [
    if (books > 0) '$books ${books == 1 ? 'book' : 'books'}',
    if (handbooks > 0) '$handbooks ${handbooks == 1 ? 'handbook' : 'handbooks'}',
  ].join(' and ');
  final ok = await showConfirmDialog(
    context,
    title: 'Delete ${ref.name}?',
    message: "The folder ${ref.name}${what.isEmpty ? '' : ' with $what'}, all its photos and videos, and your progress are deleted from this phone. This can't be undone.",
  );
  if (!ok || !context.mounted) return false;
  await AppScope.of(context).deleteShelf(ref);
  return true;
}
