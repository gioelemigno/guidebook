import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// "TITLE", "MEDIA  2 items": small caps label with a note at the right.
class FormLabel extends StatelessWidget {
  const FormLabel(this.label, {super.key, this.note, this.padding = const EdgeInsets.fromLTRB(0, 20, 0, 8)});
  final String label;
  final String? note;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Text(label.toUpperCase(), style: GbText.sectionLabel.copyWith(color: GbColors.muted)),
          const Spacer(),
          if (note != null) Text(note!, style: GbText.rowSub.copyWith(fontSize: 13)),
        ]),
      );
}

/// Filled one-line or multi-line input in the style of the forms.
class GbTextField extends StatelessWidget {
  const GbTextField({
    super.key,
    required this.controller,
    this.hint,
    this.onChanged,
    this.minLines = 1,
    this.maxLines = 1,
    this.error,
    this.autofocus = false,
    this.focusNode,
    this.mono = false,
    this.textInputAction,
    this.compact = false,
  });
  final bool compact;
  final TextEditingController controller;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final int minLines;
  final int? maxLines;
  final String? error;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool mono;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: w == 0 ? BorderSide.none : BorderSide(color: c, width: w));
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      textInputAction: textInputAction,
      keyboardType: maxLines == 1 ? TextInputType.text : TextInputType.multiline,
      style: mono ? GbText.mono.copyWith(fontSize: 14, color: GbColors.text, height: 1.5) : TextStyle(fontSize: compact ? 15 : 16, color: GbColors.text),
      cursorColor: a.main,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: compact ? 15 : 16, color: GbColors.muted),
        errorText: error,
        filled: true,
        fillColor: GbColors.card,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 14 : 16),
        border: border(Colors.transparent, 0),
        enabledBorder: border(Colors.transparent, 0),
        focusedBorder: border(a.main, 1.5),
        errorBorder: border(GbColors.danger, 1.5),
        focusedErrorBorder: border(GbColors.danger, 1.5),
      ),
    );
  }
}

/// Input with its name inside at the left and the value at the right
/// (board `EditChapter`, "Name  Setup").
class InlineNameField extends StatelessWidget {
  const InlineNameField({super.key, required this.label, required this.controller, this.onChanged, this.error, this.compact = false, this.highlight = true});
  final String label;

  /// The 52 px rows of the create forms (smaller text than the edit forms).
  final bool compact;

  /// Accent border (the field being filled in). Off for a quiet second field.
  final bool highlight;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: GbColors.card,
          borderRadius: BorderRadius.circular(compact ? 16 : 18),
          border: Border.all(color: error != null ? GbColors.danger : (highlight ? a.main : Colors.transparent), width: 1.5),
        ),
        child: Row(children: [
          Text(label, style: TextStyle(fontSize: compact ? 14.5 : 16, color: GbColors.muted)),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: compact ? 15 : 16, color: GbColors.text),
              cursorColor: a.main,
              decoration: InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: compact ? 15 : 18)),
            ),
          ),
        ]),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 0, 0),
          child: Text(error!, style: const TextStyle(fontSize: 12.5, color: GbColors.danger)),
        ),
    ]);
  }
}

/// Dragging handle and row card used by every reorderable list of the
/// editors (steps, substeps): a 6-dot grip, the text, the pencil.
class EditRow extends StatelessWidget {
  const EditRow({super.key, required this.index, required this.title, this.subtitle, required this.onEdit, this.handle = true, this.subtitleWidget});
  final int index;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final VoidCallback onEdit;
  final bool handle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Row(children: [
            if (handle)
              ReorderableDelayedDragStartListener(
                index: index,
                child: const SizedBox(width: 34, height: 44, child: Icon(Icons.drag_indicator_rounded, size: 20, color: GbColors.muted)),
              )
            else
              const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: GbText.rowTitle.copyWith(fontSize: 16)),
                if (subtitleWidget != null) ...[const SizedBox(height: 2), subtitleWidget!]
                else if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: GbText.rowSub.copyWith(fontSize: 12.5))],
              ]),
            ),
            IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20, color: GbColors.muted), onPressed: onEdit),
          ]),
        ),
      ),
    );
  }
}

/// Reorderable list that sits inside a page that already scrolls. Rows are
/// picked up by holding the grip ([EditRow]) and dropped where they should go.
class DragList extends StatelessWidget {
  const DragList({super.key, required this.count, required this.keyOf, required this.itemBuilder, required this.onReorder, this.spacing = 10, this.axis = Axis.vertical});
  final int count;

  /// Stable identity of the item at an index (a node id or a media path).
  final Object Function(int index) keyOf;
  final Widget Function(BuildContext, int) itemBuilder;
  final void Function(int from, int to) onReorder;
  final double spacing;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;
    return ReorderableListView.builder(
      shrinkWrap: true,
      scrollDirection: axis,
      physics: vertical ? const NeverScrollableScrollPhysics() : null,
      buildDefaultDragHandles: false,
      itemCount: count,
      onReorderItem: onReorder,
      proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 6, shadowColor: Colors.black, child: child),
      itemBuilder: (c, i) => Padding(
        key: ValueKey(keyOf(i)),
        padding: vertical ? EdgeInsets.only(bottom: spacing) : EdgeInsets.only(right: spacing),
        child: itemBuilder(c, i),
      ),
    );
  }
}
