import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';

/// "ESP32 is already in Electronic boards" (boards `ClashBook`, `ClashHandbook`,
/// `ClashReplace`). Resolves the choice, or null for Cancel. Replace asks once
/// more before it goes on.
Future<ClashChoice?> showClashDialog(BuildContext context, {required ImportItem item, required String shelfName}) async {
  while (true) {
    if (!context.mounted) return null;
    final choice = await showCardDialog<ClashChoice>(
      context,
      builder: (ctx) => _Clash(item: item, shelfName: shelfName),
    );
    if (choice == null) return null;
    if (choice != ClashChoice.replace) return choice;
    if (!context.mounted) return null;
    final sure = await showConfirmDialog(
      context,
      title: 'Replace ${item.name}?',
      message: item.handbook
          ? "The current ${item.name} will be deleted. Every book that links to it will use the new one. This can't be undone."
          : "The current ${item.name}, its photos and videos, and your progress in it will be deleted. This can't be undone.",
      confirmLabel: 'Replace',
    );
    if (sure) return ClashChoice.replace;
  }
}

class _Clash extends StatefulWidget {
  const _Clash({required this.item, required this.shelfName});
  final ImportItem item;
  final String shelfName;

  @override
  State<_Clash> createState() => _ClashState();
}

class _ClashState extends State<_Clash> {
  late ClashChoice _choice = widget.item.defaultChoice;

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final copy = '${i.name} (2)';
    final options = i.handbook
        ? [
            (ClashChoice.useExisting, 'Use the one already here', 'The imported copy is skipped. The imported books link to the handbook you have.'),
            (ClashChoice.keepBoth, 'Keep both', 'The new one is called $copy. The imported books link to it.'),
            (ClashChoice.replace, 'Replace', 'The current handbook is deleted. Every book that links to it uses the new one.'),
          ]
        : [
            (ClashChoice.keepBoth, 'Keep both', 'The new one is called $copy.'),
            (ClashChoice.replace, 'Replace', 'The current ${i.name}, its photos, videos and your progress in it are deleted.'),
          ];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(i.handbook ? '${i.name} is already here' : '${i.name} is already in ${widget.shelfName}', style: GbText.formTitle.copyWith(fontSize: 20)),
      const SizedBox(height: 8),
      Text(
        i.handbook
            ? 'A handbook is shared by every book in the bookshelf, so using the one you have is usually right.'
            : 'What should the app do with the book you are importing?',
        style: GbText.body,
      ),
      const SizedBox(height: 14),
      for (final o in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: RadioCard<ClashChoice>(value: o.$1, groupValue: _choice, onChanged: (v) => setState(() => _choice = v), title: o.$2, description: o.$3, radioAtEnd: true, idleColor: GbColors.card2),
        ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: DialogButton(label: 'Cancel', background: GbColors.background, foreground: GbColors.text, border: GbColors.inputBorder, onTap: () => Navigator.of(context).pop()),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DialogButton(label: 'Import', background: context.accent.main, foreground: context.accent.onMain, onTap: () => Navigator.of(context).pop(_choice)),
        ),
      ]),
    ]);
  }
}

/// "Imported": what came in and what was skipped or renamed, one Open button.
/// Resolves true when Open was pressed.
Future<bool> showImportedDialog(
  BuildContext context, {
  required InlineSpan Function(TextStyle bold) summary,
  List<InlineSpan Function(TextStyle bold)> notes = const [],
}) async {
  final r = await showCardDialog<bool>(
    context,
    dismissible: false,
    builder: (ctx) {
      final bold = GbText.body.copyWith(fontWeight: FontWeight.w700, color: GbColors.text);
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: ctx.accent.tint, shape: BoxShape.circle),
          child: Icon(Icons.check_rounded, color: ctx.accent.main),
        ),
        const SizedBox(height: 12),
        const Text('Imported', style: GbText.formTitle),
        const SizedBox(height: 10),
        Text.rich(TextSpan(style: GbText.body, children: [summary(bold)])),
        for (final n in notes) ...[
          const SizedBox(height: 10),
          Text.rich(TextSpan(style: GbText.body, children: [n(bold)])),
        ],
        const SizedBox(height: 20),
        DialogButton(label: 'Open', background: ctx.accent.main, foreground: ctx.accent.onMain, onTap: () => Navigator.of(ctx).pop(true)),
      ]);
    },
  );
  return r ?? false;
}
