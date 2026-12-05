import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../book/field_input.dart';
import '../common/shelf_ctx.dart';

/// "Step fields": the full-screen window opened from the Fields row of the step
/// and substep editors (boards `StepFields`, `StepFieldsWatch`). One input per
/// step field that the shelf type offers in this chapter. Pops the new values
/// (name -> text, empty ones left out) or null when closed without saving.
class StepFieldsScreen extends StatefulWidget {
  const StepFieldsScreen({
    super.key,
    required this.ctx,
    required this.defs,
    required this.values,
    required this.contextText,
    this.handbook = false,
  });
  final ShelfCtx ctx;

  /// The fields offered here (already limited to this chapter).
  final List<StepFieldDef> defs;

  /// What the step has now (including rows the type does not know).
  final Map<String, String> values;

  /// "Assembly · Step 1a".
  final String contextText;
  final bool handbook;

  @override
  State<StepFieldsScreen> createState() => _StepFieldsState();
}

class _StepFieldsState extends State<StepFieldsScreen> {
  late final Map<String, String> _values = {for (final d in widget.defs) d.name: widget.values[d.name] ?? ''};
  late final Map<String, TextEditingController> _ctl = {
    for (final d in widget.defs) d.name: TextEditingController(text: _values[d.name])
  };
  bool _dirty = false;

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(String name, String v) => setState(() {
        _values[name] = v;
        _dirty = true;
      });

  /// Existing rows keep their place, edited fields replace theirs, rows of
  /// fields this screen does not show are untouched, empty values are dropped.
  Map<String, String> _merged() {
    final out = <String, String>{};
    for (final e in widget.values.entries) {
      final v = _values.containsKey(e.key) ? _values[e.key]!.trim() : e.value;
      if (v.isNotEmpty) out[e.key] = v;
    }
    for (final e in _values.entries) {
      if (!out.containsKey(e.key) && e.value.trim().isNotEmpty) out[e.key] = e.value.trim();
    }
    return out;
  }

  void _save() => Navigator.of(context).pop(_merged());

  Future<void> _close() async {
    if (!_dirty || await showDiscardDialog(context)) {
      if (mounted) Navigator.of(context).pop(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.defs.map((d) => d.name).toSet();
    final other = {for (final e in widget.values.entries) if (!names.contains(e.key)) e.key: e.value};
    return widget.ctx.look(handbook: widget.handbook).scope(Builder(builder: (context) {
      return PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              FormTopBar(title: 'Step fields', context_: widget.contextText, onClose: _close),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  for (final d in widget.defs)
                    FieldInput(
                      field: FieldDef(name: d.name, description: d.description, type: d.type, options: d.options),
                      unit: d.type == FieldType.number ? d.unit : '',
                      controller: _ctl[d.name]!,
                      value: _values[d.name]!,
                      onChanged: (v) => _set(d.name, v),
                    ),
                  const Text('Only the fields you fill in are saved and shown.', style: GbText.rowSub),
                  if (other.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('OTHER FIELDS · READ-ONLY', style: GbText.sectionLabel),
                    const SizedBox(height: 6),
                    for (final e in other.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(children: [
                          Text(e.key, style: const TextStyle(fontSize: 14, color: GbColors.muted)),
                          const Spacer(),
                          Text(e.value, style: const TextStyle(fontSize: 14, color: GbColors.muted)),
                          const SizedBox(width: 6),
                          const Icon(Icons.lock_outline_rounded, size: 14, color: GbColors.muted),
                        ]),
                      ),
                  ],
                ]),
              ),
              const Divider(height: 1, color: GbColors.divider),
              Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(onPressed: _save)),
            ]),
          ),
        ),
      );
    }));
  }
}

/// The "Fields" row of the step editors: "1 of 3 filled" and the names of the
/// filled ones; a tap opens [StepFieldsScreen].
class FieldsRow extends StatelessWidget {
  const FieldsRow({super.key, required this.defs, required this.values, required this.onTap});
  final List<StepFieldDef> defs;
  final Map<String, String> values;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final filled = [for (final d in defs) if ((values[d.name] ?? '').trim().isNotEmpty) d.name];
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('fields-row'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${filled.length} of ${defs.length} filled', style: GbText.rowTitle.copyWith(fontSize: 15.5)),
                if (filled.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(filled.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.rowSub),
                ],
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
          ]),
        ),
      ),
    );
  }
}
