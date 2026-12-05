import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../app/settings_store.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/top_bars.dart';
import '../../data/data.dart';
import '../common/common_widgets.dart';
import '../export/export_screen.dart';
import '../shelf/shelf_screen.dart';
import '../transfer/open_shelf_flow.dart';

/// App settings (board `AppSettings`): Appearance, Storage, Import and export,
/// About. No accounts, sync or notifications.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  static const version = '1.0';

  Future<void> _chooseRoot(AppServices s) async {
    final f = await s.folders.pickFolder(startAt: 'Documents/Guidebook');
    if (f == null) return;
    await s.library.setRoot(f); // shelves already known are not moved
    if (mounted) setState(() {});
  }

  Future<void> _openShelfFolder() async {
    final ref = await openBookshelfFolder(context);
    if (ref == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelfScreen(ref: ref)));
  }

  /// "Export a bookshelf": the one shelf, or a choice when there are several.
  Future<void> _exportShelf(AppServices s) async {
    final shelves = [for (final x in await s.library.summaries()) if (x.status == ShelfStatus.ok) x];
    if (!mounted) return;
    if (shelves.isEmpty) {
      await showNoticeDialog(context, title: 'No bookshelf to export', message: 'Add or open a bookshelf first.');
      return;
    }
    final pick = shelves.length == 1
        ? shelves.first
        : await showCardDialog<ShelfSummary>(
            context,
            builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Export which bookshelf?', style: GbText.formTitle),
              const SizedBox(height: 12),
              for (final x in shelves) ...[
                NavRow(icon: Icons.local_library_outlined, title: x.ref.name, subtitle: 'Type · ${x.type?.name ?? 'No details'}', onTap: () => Navigator.of(ctx).pop(x)),
                const SizedBox(height: 8),
              ],
            ]),
          );
    if (pick == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ExportScreen(repo: s.repository(pick.ref), shelfName: pick.ref.name, type: pick.type ?? ShelfType.none)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final root = s.library.root;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const PageTopBar(title: 'Settings', context_: 'Library'),
          _group('APPEARANCE', [
            _row(child: const Row(children: [
              Expanded(child: Text('Theme', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
              Text('Dark', style: GbText.rowSub),
            ])),
            _row(
              last: true,
              child: ListenableBuilder(
                listenable: s.settings,
                builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Text size', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, children: [
                    for (final t in TextSize.values)
                      GbChoiceChip(
                          label: t.label,
                          selected: s.settings.textSize == t,
                          onSelected: () => s.settings.setTextSize(t)),
                  ]),
                ]),
              ),
            ),
          ]),
          _group('STORAGE', [
            _row(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Bookshelves folder', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              Text(root == null ? 'Not chosen yet' : displayPath(root.uri),
                  style: GbText.mono.copyWith(fontSize: 12, color: GbColors.muted)),
            ])),
            _nav(Icons.folder_outlined, 'Open folder', () => _chooseRoot(s), last: true),
          ]),
          _group('IMPORT AND EXPORT', [
            _nav(Icons.folder_outlined, 'Open a bookshelf folder', _openShelfFolder),
            _nav(Icons.upload_outlined, 'Export a bookshelf', () => _exportShelf(s), last: true),
          ]),
          _group('ABOUT', [
            _row(child: const Row(children: [
              Expanded(child: Text('Version', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
              Text(version, style: GbText.rowSub),
            ])),
            _nav(Icons.chat_bubble_outline_rounded, 'Send feedback', () => comingSoon(context, 'Feedback'), last: true),
          ]),
        ]),
      ),
    );
  }

  Widget _group(String title, List<Widget> rows) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(title, style: GbText.sectionLabel)),
          Container(
            decoration: BoxDecoration(color: GbColors.card, borderRadius: BorderRadius.circular(18)),
            child: Column(children: rows),
          ),
        ]),
      );

  Widget _row({required Widget child, bool last = false}) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: GbColors.divider))),
        child: child,
      );

  Widget _nav(IconData icon, String label, VoidCallback onTap, {bool last = false}) => InkWell(
        onTap: onTap,
        child: _row(
          last: last,
          child: Row(children: [
            Icon(icon, size: 20, color: GbColors.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
            const Icon(Icons.chevron_right_rounded, color: GbColors.muted),
          ]),
        ),
      );
}
