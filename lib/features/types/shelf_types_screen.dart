import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';
import 'shelf_type_screen.dart';
import 'type_form_screen.dart';

/// Shelf types: the global templates (board `ShelfTypes`), opened from the
/// Library.
class ShelfTypesScreen extends StatefulWidget {
  const ShelfTypesScreen({super.key});

  @override
  State<ShelfTypesScreen> createState() => _State();
}

class _Entry {
  _Entry(this.type, this.shelves);
  final ShelfType type;
  final List<String> shelves;
}

class _State extends State<ShelfTypesScreen> {
  Future<List<_Entry>>? _future;

  AppServices get _s => AppScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<List<_Entry>> _load() async {
    final types = await _s.types.list();
    final shelves = await _s.library.summaries();
    return [
      for (final t in types)
        _Entry(t, [for (final s in shelves) if (s.status == ShelfStatus.ok && s.type?.name == t.name) s.ref.name]),
    ];
  }

  void _reload() => setState(() {
        _future = _load();
      });

  Future<void> _open(ShelfType t) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfTypeScreen(typeName: t.name)));
    if (mounted) _reload();
  }

  /// "Import a type file": adds the type of a `.type.yaml` (see [TypeLibrary.add]).
  Future<void> _import() async {
    final f = await _s.folders.pickFile();
    if (f == null || !mounted) return;
    try {
      final r = await _s.types.addFromFile(await _s.folders.readFile(f.uri), file: f.name);
      if (!mounted) return;
      _reload();
      final msg = switch (r.outcome) {
        TypeOutcome.added => '${r.type.name} was added to Shelf types.',
        TypeOutcome.addedRenamed => '${r.type.name} was added, because yours has the same name with other fields.',
        TypeOutcome.existing => '${r.type.name} is already in Shelf types.',
      };
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: GbColors.card2, behavior: SnackBarBehavior.floating));
    } on FormatProblem catch (e) {
      if (mounted) await showNoticeDialog(context, title: "This file can't be imported", message: '${e.file}: ${e.message}');
    } catch (_) {
      if (mounted) await showNoticeDialog(context, title: "This file can't be imported", message: 'It is not a shelf type file.');
    }
  }

  Future<void> _new() async {
    final t = await Navigator.of(context).push<ShelfType>(MaterialPageRoute(builder: (_) => const TypeFormScreen()));
    if (t != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const PageTopBar(title: 'Shelf types', context_: 'Library'),
          Expanded(
            child: FutureBuilder<List<_Entry>>(
              future: _future,
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
                    child: Text('Templates for your bookshelves. Each shelf points to one type.', style: GbText.subtitle),
                  ),
                  for (final e in snap.data!) ...[
                    _TypeCard(entry: e, onTap: () => _open(e.type)),
                    const SizedBox(height: 12),
                  ],
                  DashedAddButton(label: 'New shelf type', onPressed: _new),
                  Padding(padding: const EdgeInsets.only(top: 6), child: Center(child: QuietLink(label: 'Import a type file', onPressed: _import))),
                  const SizedBox(height: 14),
                  const InfoNote(text: 'A shelf keeps a copy of its type, so it still works when you share the folder or open it in Obsidian.'),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.entry, required this.onTap});
  final _Entry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = entry.type;
    final look = ShelfLook.of(t);
    final nf = t.fields.length, nc = t.chapters.length;
    final n = entry.shelves.length;
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: look.accent.tint, borderRadius: BorderRadius.circular(14)),
              child: Icon(look.icon, color: look.accent.main, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.name, style: GbText.rowTitle.copyWith(fontSize: 19), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('$nf book ${nf == 1 ? 'field' : 'fields'} · $nc standard ${nc == 1 ? 'chapter' : 'chapters'}', style: GbText.rowSub),
                const SizedBox(height: 2),
                Text(
                  n == 0 ? 'Not used by any shelf' : 'Used by $n ${n == 1 ? 'shelf' : 'shelves'} · ${entry.shelves.join(', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GbText.rowSub.copyWith(color: n == 0 ? GbColors.muted : look.accent.main, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
          ]),
        ),
      ),
    );
  }
}
