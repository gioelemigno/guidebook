import 'package:flutter/material.dart';

import '../../app/media_picker.dart';
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/data.dart';
import '../viewer/media_widgets.dart';
import 'drawing/annotate_screen.dart';
import 'edit_session.dart';
import 'form_widgets.dart';
import 'large_video_dialog.dart';

/// The "Media" part of a step or substep editor: thumbnails (hold and drag to
/// reorder, pencil to draw on a photo, red trash to remove), then the Gallery
/// and Camera buttons (boards `Editor`, `NewSubstep`, `VideoLarge`).
class MediaSection extends StatelessWidget {
  const MediaSection({super.key, required this.session, required this.media, required this.onChanged});
  final ChapterEditSession session;
  final List<MediaRef> media;
  final ValueChanged<List<MediaRef>> onChanged;

  Future<void> _add(BuildContext context, List<PickedMedia> picked) async {
    final next = [...media];
    for (final p in picked) {
      if (p.bytes.isEmpty) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${p.name} is not an MP4 video, so it was not added.')));
        continue;
      }
      if (isLargeVideo(p) && !(context.mounted && await showLargeVideoDialog(context, p))) continue;
      next.add(await session.addMedia(p));
    }
    onChanged(next);
  }

  Future<void> _gallery(BuildContext context) async {
    final picker = AppScope.of(context).media;
    final picked = await picker.gallery();
    if (picked.isNotEmpty && context.mounted) await _add(context, picked);
  }

  Future<void> _camera(BuildContext context, Offset at) async {
    final picker = AppScope.of(context).media;
    final choice = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      color: GbColors.card2,
      items: const [
        PopupMenuItem(value: false, child: Text('Take a photo')),
        PopupMenuItem(value: true, child: Text('Record a video')),
      ],
    );
    if (choice == null) return;
    final m = choice ? await picker.cameraVideo() : await picker.cameraPhoto();
    if (m != null && context.mounted) await _add(context, [m]);
  }

  Future<void> _remove(BuildContext context, int i) async {
    final ok = await showConfirmDialog(
      context,
      title: media[i].isVideo ? 'Remove this video?' : 'Remove this image?',
      message: "It is deleted from the book when you save, unless another step uses it.",
      confirmLabel: 'Remove',
    );
    if (ok) onChanged([...media]..removeAt(i));
  }

  Future<void> _draw(BuildContext context, MediaRef m) async {
    final drawn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AnnotateScreen(repo: session.repo, book: session.book, media: m)),
    );
    if (drawn == true) onChanged([...media]); // redraw the thumbnail
  }

  @override
  Widget build(BuildContext context) {
    final n = media.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FormLabel('Media', note: n == 0 ? 'No media' : '$n ${n == 1 ? 'item' : 'items'}'),
      if (n > 0) ...[
        SizedBox(
          height: 104,
          child: DragList(
            axis: Axis.horizontal,
            count: n,
            keyOf: (i) => '${media[i].path}#$i',
            onReorder: (from, to) {
              final l = [...media];
              l.insert(to, l.removeAt(from));
              onChanged(l);
            },
            itemBuilder: (c, i) => ReorderableDelayedDragStartListener(
              index: i,
              child: _Thumb(session: session, media: media[i], onDraw: () => _draw(context, media[i]), onRemove: () => _remove(context, i)),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      Row(children: [
        Expanded(child: _AddButton(label: 'Gallery', icon: Icons.image_outlined, onTap: (_) => _gallery(context))),
        const SizedBox(width: 12),
        Expanded(child: _AddButton(label: 'Camera', icon: Icons.photo_camera_outlined, onTap: (at) => _camera(context, at))),
      ]),
    ]);
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final void Function(Offset globalPosition) onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTapUp: (d) => onTap(d.globalPosition),
        onTap: () {},
        child: CustomPaint(
          painter: DashedBox(GbColors.dashed),
          child: SizedBox(
            height: 52,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 20, color: a.main),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: a.main)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Dashed rounded outline (the same look as the "Add" buttons).
class DashedBox extends CustomPainter {
  DashedBox(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rr);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBox old) => old.color != color;
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.session, required this.media, required this.onDraw, required this.onRemove});
  final ChapterEditSession session;
  final MediaRef media;
  final VoidCallback onDraw, onRemove;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: media.isVideo
                ? ColoredBox(
                    color: GbColors.card2,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                      ),
                    ),
                  )
                : MediaImage(session.repo, session.book, media, width: 260),
          ),
        ),
        if (media.isVideo)
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: FutureBuilder<int?>(
              future: session.repo.mediaSize(session.book, media),
              builder: (context, snap) {
                final d = session.durations[media.path];
                final parts = [if (d != null) formatDuration(d), if (snap.data != null) formatSize(snap.data!)];
                return Center(
                  child: parts.isEmpty
                      ? const SizedBox()
                      : Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(10)),
                          child: Text(parts.join(' · '), style: GbText.mono.copyWith(fontSize: 11, color: Colors.white)),
                        ),
                );
              },
            ),
          ),
        if (!media.isVideo)
          Positioned(
            right: 6,
            bottom: 6,
            child: Semantics(
              button: true,
              label: 'Draw on this image',
              child: InkWell(
                key: const Key('draw-on-image'),
                customBorder: const CircleBorder(),
                onTap: onDraw,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: GbColors.background.withValues(alpha: 0.85), shape: BoxShape.circle),
                  child: Icon(Icons.edit_outlined, size: 17, color: a.main == GbColors.handbook ? a.main : GbColors.text),
                ),
              ),
            ),
          ),
        Positioned(
          left: 4,
          top: 4,
          child: Semantics(
            button: true,
            label: 'Remove',
            child: InkWell(
              key: const Key('remove-media'),
              customBorder: const CircleBorder(),
              onTap: onRemove,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: GbColors.background.withValues(alpha: 0.85), shape: BoxShape.circle),
                child: const Icon(Icons.delete_outline_rounded, size: 15, color: GbColors.danger),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
