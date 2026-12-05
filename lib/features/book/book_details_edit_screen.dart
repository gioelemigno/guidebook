import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../common/shelf_look.dart';
import 'field_input.dart';

/// Edit book details (boards `BookDetailsEdit`, `BookDetailsEditOther`). One
/// input per field of the shelf type; details from another shelf type are
/// shown read-only and are kept in the file.
class BookDetailsEditScreen extends StatefulWidget {
  const BookDetailsEditScreen({super.key, required this.repo, required this.book, required this.type, required this.meta});
  final ShelfRepository repo;
  final String book;
  final ShelfType type;
  final BookMeta meta;

  @override
  State<BookDetailsEditScreen> createState() => _State();
}

class _State extends State<BookDetailsEditScreen> {
  late final Map<String, String> _values = {
    for (final f in widget.type.fields) f.name: widget.meta.details[f.name] ?? ''
  };
  late final Map<String, TextEditingController> _ctl = {
    for (final f in widget.type.fields) f.name: TextEditingController(text: _values[f.name])
  };
  bool _dirty = false;
  bool _saving = false;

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

  /// Existing keys keep their place; field values replace theirs; keys of
  /// other shelf types are untouched; empty values are dropped.
  Map<String, String> _merged() {
    final out = <String, String>{};
    for (final e in widget.meta.details.entries) {
      final isField = _values.containsKey(e.key);
      final v = isField ? _values[e.key]!.trim() : e.value;
      if (v.isNotEmpty) out[e.key] = v;
    }
    for (final e in _values.entries) {
      if (!out.containsKey(e.key) && e.value.trim().isNotEmpty) out[e.key] = e.value.trim();
    }
    return out;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.repo.saveBookMeta(widget.book, widget.meta.copyWith(details: _merged()));
      if (mounted) Navigator.of(context).pop(true);
    } on FormatProblem catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        await showFileError(context, e);
      }
    }
  }

  Future<void> _close() async {
    if (!_dirty || await showDiscardDialog(context)) {
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ShelfLook.of(widget.type);
    final fieldNames = widget.type.fields.map((f) => f.name).toSet();
    final other = {for (final e in widget.meta.details.entries) if (!fieldNames.contains(e.key)) e.key: e.value};
    return look.scope(Builder(builder: (context) {
      return PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              FormTopBar(
                title: 'Edit details',
                context_: '${widget.book} · from the shelf type ${widget.type.name}',
                onClose: _close,
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  for (final f in widget.type.fields) FieldInput(
                    field: f,
                    controller: _ctl[f.name]!,
                    value: _values[f.name]!,
                    onChanged: (v) => _set(f.name, v),
                  ),
                  if (other.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text('OTHER DETAILS · READ-ONLY', style: GbText.sectionLabel),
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
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: SavePill(onPressed: _saving ? null : _save),
              ),
            ]),
          ),
        ),
      );
    }));
  }
}
