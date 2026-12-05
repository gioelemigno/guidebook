import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';

/// Section title in Space Grotesk with a count at the right ("Books  2").
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(20, 22, 20, 10), this.icon});
  final String title;
  final String? trailing;
  final EdgeInsets padding;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(title,
                style: GbText.formTitle.copyWith(fontSize: 18)),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 16, color: GbColors.muted),
            ],
            const Spacer(),
            if (trailing != null)
              Text(trailing!, style: GbText.rowSub.copyWith(fontSize: 13)),
          ],
        ),
      );
}

/// Breadcrumb line above a page title: "Library > Electronic boards".
class Breadcrumb extends StatelessWidget {
  const Breadcrumb({super.key, required this.parent, required this.current, this.onParent, this.color});
  final String parent;
  final String current;
  final VoidCallback? onParent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.accent.main;
    return Row(children: [
      Flexible(
        child: InkWell(
          onTap: onParent,
          child: Text(parent,
              overflow: TextOverflow.ellipsis,
              style: GbText.context.copyWith(fontSize: 13, color: c, fontWeight: FontWeight.w600)),
        ),
      ),
      const SizedBox(width: 6),
      const Icon(Icons.chevron_right_rounded, size: 16, color: GbColors.muted),
      const SizedBox(width: 6),
      Flexible(
        child: Text(current,
            overflow: TextOverflow.ellipsis,
            style: GbText.context.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    ]);
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.background, required this.color, this.icon});
  final String label;
  final Color background, color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(13)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 6)],
          Text(label, style: GbText.context.copyWith(color: color, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Placeholder for a screen that belongs to a later milestone.
void comingSoon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('$what is not available yet.'),
      backgroundColor: GbColors.card2,
      behavior: SnackBarBehavior.floating,
    ));
}

/// The "This file can't be read" window (board `FileError`). The app has not
/// changed the file.
Future<void> showFileError(BuildContext context, FormatProblem p) {
  return showDialog<void>(
    context: context,
    barrierColor: GbColors.backdrop.withValues(alpha: 0.9),
    builder: (ctx) => Dialog(
      backgroundColor: GbColors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: Color(0xFF3A1F1F), shape: BoxShape.circle),
            child: const Icon(Icons.warning_amber_rounded, color: GbColors.danger),
          ),
          const SizedBox(height: 16),
          Text("This file can't be read", style: GbText.formTitle.copyWith(fontFamily: GbFonts.text, fontSize: 20)),
          const SizedBox(height: 8),
          const Text(
              'The app has not changed it. Fix it in another editor, such as Obsidian, then open the book again.',
              style: GbText.body),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: GbColors.background, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.file, style: GbText.mono),
              const SizedBox(height: 4),
              Text.rich(TextSpan(children: [
                if (p.line != null)
                  TextSpan(text: 'Line ${p.line}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: p.message),
              ]), style: GbText.body.copyWith(color: GbColors.danger, fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: Builder(builder: (c) => Material(
                  color: c.accent.main,
                  borderRadius: BorderRadius.circular(28),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Center(
                        child: Text('OK', style: GbText.button.copyWith(fontSize: 17, color: c.accent.onMain))),
                  ),
                )),
          ),
        ]),
      ),
    ),
  );
}

/// Loads data for a screen and shows loading / error states. A [FormatProblem]
/// opens the file-error window and then leaves the screen; a lost folder shows
/// "Folder not found".
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.refresh});
  final Future<T> Function() load;

  /// Reloads whenever this notifies (the reader's progress changed).
  final Listenable? refresh;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    widget.refresh?.addListener(_changed);
    reload();
  }

  void _changed() {
    if (mounted) reload();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_changed);
    super.dispose();
  }

  Future<void> reload() async {
    try {
      final d = await widget.load().timeout(const Duration(seconds: 60));
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      if (e is FormatProblem && !_shown) {
        _shown = true;
        await showFileError(context, e);
        if (mounted) Navigator.of(context).maybePop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data != null) return widget.builder(context, _data as T, reload);
    if (_error is StorageUnavailable) {
      return const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Folder not found. Nothing was deleted.', style: GbText.body, textAlign: TextAlign.center)));
    }
    if (_error is FormatProblem) return const Scaffold(); // the error window is open
    if (_error is TimeoutException) {
      return const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(32), child: Text('This is taking too long to read. Go back and try again.', style: GbText.body, textAlign: TextAlign.center))));
    }
    if (_error != null) {
      return Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text('$_error', style: GbText.body))));
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator(strokeWidth: 2)));
  }
}

