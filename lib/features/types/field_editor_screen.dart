import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import '../edit/form_widgets.dart';
import 'item_result.dart';

/// Edit or add a book-detail field of a shelf type (boards `FieldEdit`,
/// `FieldEditChoice`, `NewField`, `DeleteField`). Pops an [ItemResult]; the
/// owner puts it into its list. Nothing is written here.
class FieldEditorScreen extends StatefulWidget {
  const FieldEditorScreen({super.key, required this.typeName, required this.accent, required this.siblings, this.field})
      : stepField = null,
        chapterNames = null;

  /// A step field of the shelf type (boards `StepFieldEdit`, `NewStepField`):
  /// adds a Unit for numbers and "Used in". Pops an `ItemResult<StepFieldDef>`.
  const FieldEditorScreen.step({
    super.key,
    required this.typeName,
    required this.accent,
    required this.siblings,
    required List<String> this.chapterNames,
    this.stepField,
  }) : field = null;
  final String typeName;
  final String accent;

  /// Names of the other fields of the type (a name can be used once).
  final List<String> siblings;

  /// Null when adding.
  final FieldDef? field;

  /// Step mode: the field being edited (null when adding) and the standard
  /// chapters it can be limited to.
  final StepFieldDef? stepField;
  final List<String>? chapterNames;

  bool get isStep => chapterNames != null;

  @override
  State<FieldEditorScreen> createState() => _State();
}

class _Option {
  _Option(String text) : controller = TextEditingController(text: text);
  final TextEditingController controller;
  final Object key = Object();
}

class _State extends State<FieldEditorScreen> {
  late final FieldDef? _initial = widget.isStep
      ? (widget.stepField == null
          ? null
          : FieldDef(
              name: widget.stepField!.name,
              description: widget.stepField!.description,
              type: widget.stepField!.type,
              options: widget.stepField!.options))
      : widget.field;
  late final _name = TextEditingController(text: _initial?.name ?? '');
  late final _description = TextEditingController(text: _initial?.description ?? '');
  late final _unit = TextEditingController(text: widget.stepField?.unit ?? '');
  late FieldType _type = _initial?.type ?? FieldType.text;
  late final List<_Option> _options = [for (final o in _initial?.options ?? const <String>[]) _Option(o)];

  /// Chapters picked in "Used in"; empty = all chapters.
  late final Set<String> _usedIn = {...?widget.stepField?.chapters};
  bool _dirty = false;
  bool _tried = false;

  bool get _isNew => _initial == null;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _unit.dispose();
    for (final o in _options) {
      o.controller.dispose();
    }
    super.dispose();
  }

  void _touch() => setState(() => _dirty = true);

  List<String> get _optionTexts =>
      [for (final o in _options) if (o.controller.text.trim().isNotEmpty) o.controller.text.trim()];

  String? get _nameError {
    if (!_tried && !_dirty) return null;
    return Names.validate(_name.text, existing: widget.siblings)?.message;
  }

  String? get _optionsError =>
      _tried && _type == FieldType.choice && _optionTexts.isEmpty ? 'Add at least one option' : null;

  void _save() {
    setState(() => _tried = true);
    if (Names.validate(_name.text, existing: widget.siblings) != null || _optionsError != null) return;
    final name = _name.text.trim();
    final description = _description.text.trim();
    final options = _type == FieldType.choice ? _optionTexts : const <String>[];
    if (widget.isStep) {
      final names = widget.chapterNames!;
      // Picking every chapter means "all chapters"; the order is the type's.
      final picked = [for (final n in names) if (_usedIn.contains(n)) n];
      Navigator.of(context).pop(ItemResult<StepFieldDef>.saved(StepFieldDef(
        name: name,
        description: description,
        type: _type,
        options: options,
        unit: _type == FieldType.number ? _unit.text.trim() : '',
        chapters: picked.length == names.length ? const [] : picked,
      )));
      return;
    }
    Navigator.of(context).pop(ItemResult<FieldDef>.saved(FieldDef(name: name, description: description, type: _type, options: options)));
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete the field “${_initial!.name}”?',
      message: 'It will be removed from the shelf type ${widget.typeName}. This can\'t be undone.',
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pop(widget.isStep ? const ItemResult<StepFieldDef>.deleted() : const ItemResult<FieldDef>.deleted());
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
                title: _isNew ? 'New field' : 'Edit field',
                context_: '${widget.isStep ? 'Step field' : 'Book detail'} · ${widget.typeName}',
                onClose: _close,
                onDelete: _isNew ? null : _delete,
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  const FormLabel('Name', padding: EdgeInsets.fromLTRB(0, 12, 0, 8)),
                  GbTextField(
                    controller: _name,
                    hint: 'For example Voltage',
                    autofocus: _isNew,
                    error: _nameError,
                    onChanged: (_) => _touch(),
                  ),
                  const FormLabel('Description'),
                  GbTextField(
                    controller: _description,
                    minLines: 3,
                    maxLines: 4,
                    onChanged: (_) => _touch(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
                    child: Text(widget.isStep ? 'Shown as help when you fill in a step.' : 'Shown as help when you fill in a book\'s details.', style: GbText.rowSub),
                  ),
                  const FormLabel('Type'),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final t in FieldType.values)
                      _TypeChoice(
                        label: switch (t) { FieldType.text => 'Text', FieldType.number => 'Number', FieldType.choice => 'Choice' },
                        selected: _type == t,
                        onTap: () => setState(() {
                          _type = t;
                          _dirty = true;
                        }),
                      ),
                  ]),
                  if (_type == FieldType.number && widget.isStep) ...[
                    const FormLabel('Unit', note: 'Optional'),
                    GbTextField(controller: _unit, hint: 'For example N·m', onChanged: (_) => _touch()),
                  ],
                  if (_type == FieldType.choice) ..._optionsBlock(),
                  if (widget.isStep) ..._usedInBlock(),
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

  bool get _allChapters => _usedIn.isEmpty || _usedIn.length == widget.chapterNames!.length;

  List<Widget> _usedInBlock() => [
        const FormLabel('Used in'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GbChoiceChip(
            label: 'All chapters',
            selected: _allChapters,
            onSelected: () => setState(() {
              _usedIn.clear();
              _dirty = true;
            }),
          ),
          for (final n in widget.chapterNames!)
            GbChoiceChip(
              label: n,
              selected: !_allChapters && _usedIn.contains(n),
              onSelected: () => setState(() {
                if (_allChapters) _usedIn.clear();
                if (!_usedIn.remove(n)) _usedIn.add(n);
                _dirty = true;
              }),
            ),
        ]),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 10, 0, 0),
          child: Text('Custom chapters of a book only offer the fields used in all chapters.', style: GbText.rowSub),
        ),
      ];

  List<Widget> _optionsBlock() => [
        FormLabel('Options', note: '${_optionTexts.length} ${_optionTexts.length == 1 ? 'choice' : 'choices'}'),
        for (var i = 0; i < _options.length; i++)
          Padding(
            key: ValueKey(_options[i].key),
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.only(left: 16),
              decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _options[i].controller,
                    onChanged: (_) => _touch(),
                    style: const TextStyle(fontSize: 16, color: GbColors.text),
                    cursorColor: context.accent.main,
                    decoration: const InputDecoration(
                        border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove option',
                  icon: const Icon(Icons.close_rounded, size: 20, color: GbColors.muted),
                  onPressed: () => setState(() {
                    _options.removeAt(i).controller.dispose();
                    _dirty = true;
                  }),
                ),
              ]),
            ),
          ),
        if (_optionsError != null)
          Padding(padding: const EdgeInsets.only(bottom: 8, left: 4), child: Text(_optionsError!, style: const TextStyle(fontSize: 12.5, color: GbColors.danger))),
        DashedAddButton(
          label: 'Add an option',
          onPressed: () => setState(() {
            _options.add(_Option(''));
            _dirty = true;
          }),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 10, 0, 0),
          child: Text('The book shows these as a list of choices. The book stores only the one picked.', style: GbText.rowSub),
        ),
      ];
}

/// Pill with a round radio mark: "(o) Text".
class _TypeChoice extends StatelessWidget {
  const _TypeChoice({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? a.tint : GbColors.card,
        shape: StadiumBorder(side: BorderSide(color: selected ? a.main : Colors.transparent, width: 1.2)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? a.tint : Colors.white,
                    border: selected ? Border.all(color: a.main, width: 2) : null,
                  ),
                  child: selected ? Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: a.main))) : null,
                ),
                const SizedBox(width: 10),
                Text(label, style: GbText.button.copyWith(fontSize: 15, color: GbColors.text)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
