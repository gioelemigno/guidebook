import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';

/// "5 book fields · 3 standard chapters".
String typeCounts(ShelfType t) {
  final f = t.fields.length, c = t.chapters.length;
  return '$f book ${f == 1 ? 'field' : 'fields'} · $c standard ${c == 1 ? 'chapter' : 'chapters'}';
}

/// A shelf type as a radio card with its icon (boards `NewShelf`, `PickShelfType`).
/// Shows in the accent of that type.
class TypeRadioCard extends StatelessWidget {
  const TypeRadioCard({super.key, required this.type, required this.selected, required this.onTap});
  final ShelfType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = ShelfLook.of(type);
    return Theme(
      data: Theme.of(context).copyWith(extensions: [look.accent]),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: RadioCard<bool>(
          value: true,
          groupValue: selected,
          onChanged: (_) => onTap(),
          radioAtEnd: true,
          title: type.name,
          description: typeCounts(type),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: look.accent.tint, borderRadius: BorderRadius.circular(12)),
            child: Icon(look.icon, size: 22, color: look.accent.main),
          ),
        ),
      ),
    );
  }
}

/// The "No details" choice for a folder opened without a shelf type.
class NoDetailsCard extends StatelessWidget {
  const NoDetailsCard({super.key, required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: RadioCard<bool>(
          value: true,
          groupValue: selected,
          onChanged: (_) => onTap(),
          radioAtEnd: true,
          title: 'No details',
          description: 'No book fields, no standard chapters',
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: GbColors.card2, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.menu_book_outlined, size: 22, color: GbColors.muted),
          ),
        ),
      );
}
