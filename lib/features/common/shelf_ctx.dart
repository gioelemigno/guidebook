import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import 'shelf_look.dart';

/// What every screen below a bookshelf needs to know: where the files are,
/// the shelf's name for the breadcrumbs, and its type for the colours.
class ShelfCtx {
  const ShelfCtx({required this.repo, required this.shelfName, required this.type});
  final ShelfRepository repo;
  final String shelfName;
  final ShelfType type;

  /// Handbooks are blue whatever the shelf type.
  ShelfLook look({bool handbook = false}) =>
      handbook ? const ShelfLook(GbAccent.handbook, Icons.menu_book_outlined) : ShelfLook.of(type);
}
