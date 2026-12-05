import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'type_sections.dart';

/// New shelf type, empty or as a copy of another (boards `NewShelfType`,
/// `NewShelfTypeCopy`). Nothing exists until Save; no "Update bookshelves"
/// question because no shelf uses the new type yet. Pops the created type.
class TypeFormScreen extends StatefulWidget {
  const TypeFormScreen({super.key, this.copyOf});
  final ShelfType? copyOf;

  @override
  State<TypeFormScreen> createState() => _State();
}

class _State extends State<TypeFormScreen> {
  late final _name = TextEditingController(text: widget.copyOf == null ? '' : '${widget.copyOf!.name} copy');
  late List<FieldDef> _fields = [...?widget.copyOf?.fields];
  late List<StandardChapter> _chapters = [...?widget.copyOf?.chapters];
  String? _error;
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final types = AppScope.of(context).types;
    final problem = await types.checkName(_name.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _saving = true);
    final c = widget.copyOf;
    final t = ShelfType(
      name: _name.text.trim(),
      accent: c?.accent ?? 'green',
      icon: c?.icon ?? 'chip',
      fields: _fields,
      chapters: _chapters,
      stepFields: c?.stepFields ?? const [],
    );
    try {
      await types.create(t);
      if (mounted) Navigator.of(context).pop(t);
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '${e.message}';
        });
      }
    }
  }

  Future<void> _close() async {
    if (!_dirty || await showDiscardDialog(context)) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ShelfLook.of(widget.copyOf);
    final accent = widget.copyOf?.accent ?? 'green';
    final typeName = _name.text.trim().isEmpty ? 'New shelf type' : _name.text.trim();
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
                title: 'New shelf type',
                context_: widget.copyOf == null ? 'Shelf types' : 'Copy of ${widget.copyOf!.name}',
                onClose: _close,
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  const FormLabel('Name', padding: EdgeInsets.fromLTRB(0, 12, 0, 8)),
                  GbTextField(
                    controller: _name,
                    hint: 'For example Board programming',
                    autofocus: widget.copyOf == null,
                    error: _error,
                    onChanged: (_) => setState(() {
                      _dirty = true;
                      _error = null;
                    }),
                  ),
                  FieldsSection(typeName: typeName, accent: accent, fields: _fields, onChanged: (v) => setState(() {
                        _fields = v;
                        _dirty = true;
                      })),
                  ChaptersSection(typeName: typeName, accent: accent, chapters: _chapters, onChanged: (v) => setState(() {
                        _chapters = v;
                        _dirty = true;
                      })),
                ]),
              ),
              const Divider(height: 1, color: GbColors.divider),
              Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(onPressed: _saving ? null : _save)),
            ]),
          ),
        ),
      );
    }));
  }
}
