import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/media_picker.dart';
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';

/// Page of a create form: close X + title, a scrolling body, the Save pill
/// pinned at the bottom, and "Discard your changes?" when closing with input.
class CreateFormPage extends StatelessWidget {
  const CreateFormPage({
    super.key,
    required this.title,
    this.context_,
    required this.dirty,
    required this.saveLabel,
    required this.onSave,
    required this.children,
  });
  final String title;
  final String? context_;
  final bool dirty;
  final String saveLabel;
  final VoidCallback? onSave;
  final List<Widget> children;

  Future<void> _close(BuildContext context) async {
    if (!dirty || await showDiscardDialog(context)) {
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close(context);
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              FormTopBar(title: title, context_: context_, onClose: () => _close(context)),
              Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: children)),
              const Divider(height: 1, color: GbColors.divider),
              Padding(padding: const EdgeInsets.only(top: 12, bottom: 24), child: SavePill(label: saveLabel, onPressed: onSave)),
            ]),
          ),
        ),
      );
}

/// "TITLE", "COVER PHOTO": small caps label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.top = 20});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.fromLTRB(4, top, 0, 8), child: Text(text.toUpperCase(), style: GbText.sectionLabel));
}

/// Gallery and Camera buttons for the cover photo; shows the chosen photo
/// with a small X to take it away.
class CoverPicker extends StatelessWidget {
  const CoverPicker({super.key, required this.picked, required this.onChanged});
  final PickedMedia? picked;
  final ValueChanged<PickedMedia?> onChanged;

  Future<void> _gallery(BuildContext context) async {
    final l = await AppScope.of(context).media.gallery();
    final photo = l.where((m) => !m.isVideo && m.bytes.isNotEmpty).firstOrNull;
    if (photo != null) onChanged(photo);
  }

  Future<void> _camera(BuildContext context) async {
    final p = await AppScope.of(context).media.cameraPhoto();
    if (p != null && p.bytes.isNotEmpty) onChanged(p);
  }

  @override
  Widget build(BuildContext context) {
    final p = picked;
    if (p != null) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(p.bytes, width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 64, height: 64)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.rowTitle.copyWith(fontSize: 15))),
          IconButton(tooltip: 'Remove the cover photo', icon: const Icon(Icons.close_rounded, color: GbColors.muted), onPressed: () => onChanged(null)),
        ]),
      );
    }
    return Row(children: [
      Expanded(child: _PickButton(label: 'Gallery', icon: Icons.image_outlined, onTap: () => _gallery(context))),
      const SizedBox(width: 12),
      Expanded(child: _PickButton(label: 'Camera', icon: Icons.photo_camera_outlined, onTap: () => _camera(context))),
    ]);
  }
}

class _PickButton extends StatelessWidget {
  const _PickButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: GbColors.card,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: SizedBox(
              height: 56,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 20),
                const SizedBox(width: 8),
                Text(label, style: GbText.button.copyWith(fontSize: 15, color: GbColors.text)),
              ]),
            ),
          ),
        ),
      );
}

/// A detail row of the New book form: its name at the left, the value at the
/// right ("MCU  RP2040 dual core", hint "Optional"). Choice fields show their
/// options as chips.
class DetailInput extends StatelessWidget {
  const DetailInput({super.key, required this.field, required this.controller, required this.onChanged});
  final FieldDef field;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    if (field.type == FieldType.choice) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(field.name, style: const TextStyle(fontSize: 14.5, color: GbColors.muted)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in field.options)
                GbChoiceChip(
                  label: o,
                  selected: controller.text == o,
                  onSelected: () {
                    controller.text = controller.text == o ? '' : o;
                    onChanged();
                  },
                ),
            ]),
          ]),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Text(field.name, style: const TextStyle(fontSize: 14.5, color: GbColors.muted)),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged(),
              textAlign: TextAlign.end,
              keyboardType: field.type == FieldType.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              style: const TextStyle(fontSize: 15, color: GbColors.text),
              cursorColor: a.main,
              decoration: const InputDecoration(
                hintText: 'Optional',
                hintStyle: TextStyle(fontSize: 15, color: GbColors.muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Add the standard chapters" check row.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Semantics(
      checked: value,
      child: Material(
        color: GbColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: value ? a.main : null,
                  borderRadius: BorderRadius.circular(6),
                  border: value ? null : Border.all(color: GbColors.dashed, width: 2),
                ),
                child: value ? Icon(Icons.check_rounded, size: 18, color: a.onMain) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: GbText.rowTitle.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: GbText.rowSub.copyWith(fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Text for a name that was refused (`Names.validate`), with the board's wording
/// for the "already used" case: "Already used in Electronic boards. Choose another name."
String nameMessage(NameProblem p, {String? usedIn}) =>
    p.kind == NameProblemKind.alreadyUsed && usedIn != null ? 'Already used in $usedIn. Choose another name.' : p.message;

/// The rule line under a name that has a forbidden character (board `NewChapterError`).
const nameRule = "Up to 80 characters. Letters, numbers, spaces and - _ . , ( ) & ' +";

Uint8List? bytesOf(PickedMedia? m) => m?.bytes;
