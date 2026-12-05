import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../data/data.dart';

/// Input for one book detail, as the shelf type defines it: a text box, a
/// number box or a row of choices (board `BookDetailsEdit`).
class FieldInput extends StatelessWidget {
  const FieldInput({super.key, required this.field, required this.controller, required this.value, required this.onChanged, this.unit = ''});
  final FieldDef field;

  /// Shown after the number (a step field of type number, for example `N·m`).
  final String unit;
  final TextEditingController controller;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(field.name.toUpperCase(), style: GbText.sectionLabel.copyWith(color: GbColors.muted)),
        if (field.description.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 2), child: Text(field.description, style: GbText.rowSub)),
        const SizedBox(height: 8),
        if (field.type == FieldType.choice)
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in field.options)
              GbChoiceChip(label: o, selected: value == o, onSelected: () => onChanged(value == o ? '' : o)),
            // A value written outside the app that is not in the list stays selectable.
            if (value.isNotEmpty && !field.options.contains(value))
              GbChoiceChip(label: value, selected: true, onSelected: () => onChanged('')),
          ])
        else
          TextField(
            controller: controller,
            onChanged: onChanged,
            keyboardType: field.type == FieldType.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            style: const TextStyle(fontSize: 16, color: GbColors.text),
            cursorColor: context.accent.main,
            decoration: InputDecoration(
              suffixText: unit.isEmpty ? null : unit,
              suffixStyle: const TextStyle(fontSize: 15, color: GbColors.muted),
              filled: true,
              fillColor: GbColors.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: context.accent.main, width: 1.5)),
            ),
          ),
      ]),
    );
  }
}
