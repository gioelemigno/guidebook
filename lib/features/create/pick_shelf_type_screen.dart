import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import 'create_widgets.dart';
import 'type_choice.dart';

/// Shelf type for a folder with no `.guidebook` (board `PickShelfType`). Pops
/// a [PickedType]; `type == null` is "No details".
class PickShelfTypeScreen extends StatefulWidget {
  const PickShelfTypeScreen({super.key, required this.folder});
  final PickedFolder folder;

  @override
  State<PickShelfTypeScreen> createState() => _State();
}

class PickedType {
  const PickedType(this.type);
  final ShelfType? type;
}

class _State extends State<PickShelfTypeScreen> {
  List<ShelfType>? _types;
  ShelfType? _type;
  bool _none = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_types == null) {
      AppScope.of(context).types.list().then((l) {
        if (mounted) {
          setState(() {
            _types = l;
            _type = l.isEmpty ? null : l.first;
            _none = l.isEmpty;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CreateFormPage(
      title: 'Shelf type',
      context_: 'Folder · ${widget.folder.name}',
      dirty: false,
      saveLabel: 'Open bookshelf',
      onSave: _types == null ? null : () => Navigator.of(context).pop(PickedType(_none ? null : _type)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Text.rich(TextSpan(style: GbText.rowSub.copyWith(fontSize: 14, height: 1.45), children: [
            const TextSpan(text: 'This folder has no '),
            TextSpan(text: '.guidebook', style: GbText.mono.copyWith(fontSize: 13, color: GbColors.text)),
            const TextSpan(text: ' folder. Each folder with '),
            TextSpan(text: '.md', style: GbText.mono.copyWith(fontSize: 13, color: GbColors.text)),
            const TextSpan(text: ' files becomes a book. The books are not changed until you edit them.'),
          ])),
        ),
        const SectionLabel('Shelf type'),
        for (final t in _types ?? const <ShelfType>[])
          TypeRadioCard(type: t, selected: !_none && _type?.name == t.name, onTap: () => setState(() {
                _type = t;
                _none = false;
              })),
        NoDetailsCard(selected: _none, onTap: () => setState(() => _none = true)),
      ],
    );
  }
}
