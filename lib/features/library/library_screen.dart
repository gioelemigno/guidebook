import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/gb_sheet.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../create/new_shelf_screen.dart';
import '../settings/app_settings_screen.dart';
import '../shelf/shelf_screen.dart';
import '../types/shelf_types_screen.dart';
import '../transfer/guide_flows.dart';
import '../transfer/open_shelf_flow.dart';
import 'shelf_card.dart';

/// Library: the home screen (boards `Main`, `MainEmpty`, `MainMissing`).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  Future<List<ShelfSummary>>? _future;
  int _typeCount = 0;

  AppServices get _s => AppScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future == null) {
      _future = _s.library.summaries();
      WidgetsBinding.instance.addPostFrameCallback((_) => _firstRun());
    }
    _loadTypeCount();
  }

  /// First run: the bookshelves folder and the built-in shelf (FORMAT.md section 11).
  Future<void> _firstRun() async {
    if (!mounted || _s.registry.builtInDone) return;
    if (await firstRun(context) && mounted) _refresh();
  }

  Future<void> _restoreGuide() async {
    final ref = await restoreGuide(context);
    if (!mounted) return;
    await _refresh();
    if (ref != null && mounted) await _open(ShelfSummary(ref: ref, status: ShelfStatus.ok));
  }

  Future<void> _loadTypeCount() async {
    final n = (await _s.types.list()).length;
    if (mounted && n != _typeCount) setState(() => _typeCount = n);
  }

  Future<void> _refresh() async {
    _loadTypeCount();
    final f = _s.library.summaries();
    setState(() {
      _future = f;
    });
    await f;
  }

  Future<void> _open(ShelfSummary s) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScreen(ref: s.ref)));
    if (mounted) _refresh();
  }

  Future<void> _openTypes() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShelfTypesScreen()));
    if (mounted) _refresh();
  }

  Future<void> _chooseAgain(ShelfSummary s) async {
    final f = await _s.folders.pickFolder(startAt: 'Documents/Guidebook');
    if (f == null) return;
    await _s.library.relink(s.ref, f);
    _refresh();
  }

  /// Sheet "Add a bookshelf" (board `NewShelfKind`). Only "Open a bookshelf
  /// folder" exists in this milestone; "New bookshelf" comes with M7.
  Future<void> _add() async {
    final choice = await showGbSheet<String>(
      context,
      title: 'Add a bookshelf',
      subtitle: 'A bookshelf is a folder of Markdown files.',
      builder: (ctx) => Column(children: [
        SheetOption(
            icon: Icons.add_rounded,
            title: 'New bookshelf',
            description: 'Start an empty shelf and choose its type.',
            onTap: () => Navigator.of(ctx).pop('new')),
        SheetOption(
            icon: Icons.folder_open_outlined,
            title: 'Open a bookshelf folder',
            description: 'Pick an existing folder, for example one copied from another device or used in Obsidian. Opens the folder picker.',
            tint: GbColors.card2,
            color: GbColors.text,
            onTap: () => Navigator.of(ctx).pop('open')),
      ]),
    );
    if (!mounted) return;
    if (choice == 'new') {
      await _newShelf();
    } else if (choice == 'open') {
      await _openFolder();
    }
  }

  Future<void> _newShelf() async {
    if (_s.library.root == null) {
      final f = await _s.folders.pickFolder(startAt: 'Documents/Guidebook');
      if (f == null) return;
      await _s.library.setRoot(f);
      if (!mounted) return;
    }
    final ref = await Navigator.of(context).push<ShelfRef>(MaterialPageRoute(builder: (_) => const NewShelfScreen()));
    if (!mounted) return;
    await _refresh();
    if (ref != null && mounted) await _open(ShelfSummary(ref: ref, status: ShelfStatus.ok));
  }

  Future<void> _openFolder() async {
    final ref = await openBookshelfFolder(context);
    if (!mounted) return;
    if (ref != null) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScreen(ref: ref)));
    }
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LibraryTopBar(
            title: 'Library',
            subtitle: 'Your bookshelves of step-by-step guides',
            action: GbIconButton(
              icon: Icons.settings_outlined,
              label: 'App settings',
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AppSettingsScreen()));
                if (mounted) _refresh();
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Text('BOOKSHELVES', style: GbText.sectionLabel),
          ),
          Expanded(
            child: FutureBuilder<List<ShelfSummary>>(
              future: _future,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return snap.hasError
                      ? Center(child: Text('${snap.error}', style: GbText.body))
                      : const Center(child: CircularProgressIndicator(strokeWidth: 2));
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      if (snap.data!.isEmpty) ...[
                        const SizedBox(height: 22),
                        _Empty(onAdd: _add, onRestore: _restoreGuide, hasRoot: _s.library.root != null),
                      ] else ...[
                        for (final s in snap.data!) ...[
                          ShelfCard(summary: s, onOpen: () => _open(s), onChooseAgain: () => _chooseAgain(s)),
                          const SizedBox(height: 14),
                        ],
                        DashedAddButton(label: 'Add a bookshelf', onPressed: _add),
                      ],
                      const SizedBox(height: 14),
                      NavRow(
                        icon: Icons.layers_outlined,
                        title: 'Shelf types',
                        subtitle: _typesLine(),
                        onTap: _openTypes,
                      ),
                      const SizedBox(height: 14),
                      const InfoNote(
                        text:
                            'A bookshelf is a normal folder of Markdown files. Open the same folder in Obsidian, or copy it to another device.',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  String _typesLine() => '$_typeCount ${_typeCount == 1 ? 'template' : 'templates'} for your bookshelves';
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd, required this.onRestore, required this.hasRoot});
  final VoidCallback onAdd;
  final VoidCallback onRestore;
  final bool hasRoot;

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: GbColors.card2, borderRadius: BorderRadius.circular(24)),
          child: const Icon(Icons.local_library_outlined, size: 34, color: GbColors.muted),
        ),
        const SizedBox(height: 18),
        const Text('No bookshelves yet', style: GbText.formTitle, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(
              hasRoot
                  ? 'A bookshelf is a folder that holds your guides.'
                  : 'A bookshelf is a folder that holds your guides. Choose where yours live in Settings, or open a folder.',
              style: GbText.body,
              textAlign: TextAlign.center),
        ),
        const SizedBox(height: 22),
        DashedAddButton(label: 'Add a bookshelf', onPressed: onAdd),
        const SizedBox(height: 6),
        QuietLink(label: 'Restore the Guidebook guide', onPressed: onRestore),
      ]);
}
