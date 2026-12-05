import 'package:flutter/material.dart';
import '../theme/tokens.dart';

/// Bottom sheet: handle, title, optional subtitle, X at the right, no Save.
/// Only for the screens listed in DESIGN_BRIEF.md section 5.
Future<T?> showGbSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: GbColors.background,
    barrierColor: GbColors.backdrop.withValues(alpha: 0.8),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: GbColors.dashed, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: GbText.pageTitle.copyWith(fontSize: 20)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(subtitle, style: GbText.rowSub.copyWith(fontSize: 13)),
                      ],
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Close',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(ctx).pop(),
                    child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.close_rounded, size: 24)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

/// A tappable row for sheets ("Tap a row to pick"): tinted card, bold label.
class SheetRow extends StatelessWidget {
  const SheetRow({super.key, required this.label, this.subtitle, required this.onTap, this.color});
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label,
                        style: GbText.rowTitle.copyWith(color: color ?? GbColors.text)),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: GbText.rowSub),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sheet choice with an icon tile, a title and a longer description
/// (boards `NewKind` and `NewShelfKind`).
class SheetOption extends StatelessWidget {
  const SheetOption({super.key, required this.icon, required this.title, required this.description, required this.onTap, this.tint, this.color});
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  /// Tile colours; the shelf type accent when null.
  final Color? tint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: tint ?? a.tint, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 22, color: color ?? a.main),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: GbText.rowTitle),
                  const SizedBox(height: 3),
                  Text(description, style: GbText.rowSub.copyWith(fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
