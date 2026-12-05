import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'item_result.dart';

/// Edit or add a standard chapter of a shelf type (boards `ChapterTypeEdit`,
/// `NewStdChapter`, `DeleteStdChapter`). Pops an [ItemResult]; nothing is
/// written here.
class ChapterTypeEditorScreen extends StatefulWidget {
  const ChapterTypeEditorScreen({super.key, required this.typeName, required this.accent, required this.siblings, this.chapter});
  final String typeName;
  final String accent;

  /// Names of the other standard chapters of the type.
  final List<String> siblings;

  /// Null when adding.
  final StandardChapter? chapter;

  @override
  State<ChapterTypeEditorScreen> createState() => _State();
}

class _State extends State<ChapterTypeEditorScreen> {
  late final _name = TextEditingController(text: widget.chapter?.name ?? '');
  late final _description = TextEditingController(text: widget.chapter?.description ?? '');
  bool _dirty = false;
  bool _tried = false;

  bool get _isNew => widget.chapter == null;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  String? get _nameError => (_tried || _dirty) ? Names.validate(_name.text, existing: widget.siblings)?.message : null;

  void _save() {
    setState(() => _tried = true);
    if (Names.validate(_name.text, existing: widget.siblings) != null) return;
    Navigator.of(context).pop(ItemResult<StandardChapter>.saved(StandardChapter(name: _name.text.trim(), description: _description.text.trim())));
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete the standard chapter “${widget.chapter!.name}”?',
      message: 'It will no longer be offered in new books of ${widget.typeName}. Chapters already in books stay. This can\'t be undone.',
    );
    if (ok && mounted) Navigator.of(context).pop(const ItemResult<StandardChapter>.deleted());
  }

  Future<void> _close() async {
    if (!_dirty || await showDiscardDialog(context)) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShelfLook(ShelfLook.accentFor(widget.accent), ShelfLook.iconFor(null)).scope(Builder(builder: (context) {
      return PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              FormTopBar(
                title: _isNew ? 'New chapter' : 'Edit chapter',
                context_: 'Standard chapter · ${widget.typeName}',
                onClose: _close,
                onDelete: _isNew ? null : _delete,
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  const FormLabel('Name', padding: EdgeInsets.fromLTRB(0, 12, 0, 8)),
                  GbTextField(controller: _name, hint: 'For example Setup', autofocus: _isNew, error: _nameError, onChanged: (_) => setState(() => _dirty = true)),
                  const FormLabel('Description'),
                  GbTextField(controller: _description, minLines: 3, maxLines: 4, onChanged: (_) => setState(() => _dirty = true)),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(0, 8, 0, 0),
                    child: Text('New books offer this chapter, with its description, as a starting point.', style: GbText.rowSub),
                  ),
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
