import 'package:flutter/material.dart';

import '../../app/media_picker.dart';
import '../../core/theme/tokens.dart';

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatSize(int bytes) {
  if (bytes >= 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).round()} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

/// "Add this large video?" (board `VideoLarge`): asked for a video longer than
/// 2 minutes or larger than 100 MB. Resolves true on "Add video".
Future<bool> showLargeVideoDialog(BuildContext context, PickedMedia video) async {
  final accent = context.accent;
  final facts = [
    if (video.duration != null) formatDuration(video.duration!),
    formatSize(video.size),
  ].join(' · ');
  final ok = await showDialog<bool>(
    context: context,
    barrierColor: GbColors.backdrop.withValues(alpha: 0.85),
    builder: (ctx) => Dialog(
      backgroundColor: GbColors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: accent.done, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.videocam_outlined, color: accent.main, size: 22),
          ),
          const SizedBox(height: 16),
          const Text('Add this large video?', style: GbText.formTitle),
          const SizedBox(height: 8),
          const Text('It makes the bookshelf and its export larger. Videos are copied as they are, not compressed.', style: GbText.body),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: GbColors.card2, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: GbColors.backdrop.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.videocam_outlined, color: accent.main, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(facts, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: GbColors.text)),
                  Text(video.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GbText.mono.copyWith(fontSize: 12, color: GbColors.muted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: _Btn(label: 'Cancel', bg: GbColors.background, fg: GbColors.text, border: true, onTap: () => Navigator.of(ctx).pop(false))),
            const SizedBox(width: 10),
            Expanded(child: _Btn(label: 'Add video', bg: accent.main, fg: accent.onMain, onTap: () => Navigator.of(ctx).pop(true))),
          ]),
        ]),
      ),
    ),
  );
  return ok ?? false;
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, required this.bg, required this.fg, required this.onTap, this.border = false});
  final String label;
  final Color bg, fg;
  final bool border;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        shape: StadiumBorder(side: border ? const BorderSide(color: GbColors.inputBorder) : BorderSide.none),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(height: 48, child: Center(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)))),
        ),
      );
}
