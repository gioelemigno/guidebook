import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../data/data.dart';
import '../edit/form_widgets.dart';
import '../types/type_form_screen.dart';
import 'create_widgets.dart';
import 'type_choice.dart';

/// New bookshelf (board `NewShelf`): a name and a shelf type. Pops the new
/// [ShelfRef].
class NewShelfScreen extends StatefulWidget {
  const NewShelfScreen({super.key});

  @override
  State<NewShelfScreen> createState() => _State();
}

class _State extends State<NewShelfScreen> {
  final _name = TextEditingController();
  List<ShelfType>? _types;
  ShelfType? _type;
  String? _error;
  bool _dirty = false;
  bool _saving = false;

  AppServices get _s => AppScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_types == null) _load();
  }

  Future<void> _load({String? select}) async {
    final all = await _s.types.list();
    if (!mounted) return;
    setState(() {
      _types = all;
      _type = all.where((t) => t.name == (select ?? _type?.name)).firstOrNull ?? (all.isEmpty ? null : all.first);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _newType() async {
    final t = await Navigator.of(context).push<ShelfType>(MaterialPageRoute(builder: (_) => const TypeFormScreen()));
    if (t != null) await _load(select: t.name);
  }

  Future<void> _create() async {
    final problem = await _s.library.checkShelfName(_name.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _saving = true);
    try {
      final ref = await _s.library.createShelf(_name.text, _type ?? ShelfType.none);
      if (mounted) Navigator.of(context).pop(ref);
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '${e.message}';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = "The folder couldn't be created here.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final root = _s.library.root;
    final types = _types ?? const <ShelfType>[];
    return CreateFormPage(
      title: 'New bookshelf',
      dirty: _dirty,
      saveLabel: 'Create bookshelf',
      onSave: _saving || _type == null ? null : _create,
      children: [
        const SectionLabel('Name', top: 8),
        GbTextField(
          compact: true,
          controller: _name,
          hint: 'For example Electronic boards',
          autofocus: true,
          error: _error,
          onChanged: (_) => setState(() {
            _dirty = true;
            _error = null;
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
          child: Text.rich(TextSpan(style: GbText.rowSub, children: [
            const TextSpan(text: 'Becomes the folder name: '),
            TextSpan(
                text: '${root?.name ?? 'Guidebook'}/${_name.text.trim().isEmpty ? '…' : _name.text.trim()}',
                style: GbText.mono.copyWith(fontSize: 12.5, color: GbColors.text)),
          ])),
        ),
        const SectionLabel('Shelf type'),
        for (final t in types)
          TypeRadioCard(
            type: t,
            selected: _type?.name == t.name,
            onTap: () => setState(() {
              _type = t;
              _dirty = true;
            }),
          ),
        DashedAddButton(label: 'New shelf type', onPressed: _newType, neutral: true),
        const SizedBox(height: 14),
        const InfoNote(text: 'The shelf keeps a copy of the type in .guidebook/type.yaml, so it stays complete when shared.'),
      ],
    );
  }
}
