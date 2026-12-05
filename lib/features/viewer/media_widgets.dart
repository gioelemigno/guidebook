import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';

/// Photos read from the shelf, kept in memory for a while so going back and
/// forth between substeps does not read the folder again.
class MediaCache {
  MediaCache._();
  static final LinkedHashMap<String, Uint8List> _items = LinkedHashMap();
  static int _bytes = 0;
  static const _budget = 48 * 1024 * 1024;

  /// Forgets a picture that was just replaced (a saved drawing).
  static void invalidate(ShelfRepository repo, String book, MediaRef m) {
    final old = _items.remove('${repo.shelfKey}|${repo.mediaPath(book, m)}');
    if (old != null) _bytes -= old.length;
  }

  static Future<Uint8List> read(ShelfRepository repo, String book, MediaRef m) async {
    final key = '${repo.shelfKey}|${repo.mediaPath(book, m)}';
    final hit = _items.remove(key);
    if (hit != null) {
      _items[key] = hit; // most recently used last
      return hit;
    }
    final data = await repo.readMedia(book, m);
    _items[key] = data;
    _bytes += data.length;
    while (_bytes > _budget && _items.length > 1) {
      final oldest = _items.keys.first;
      _bytes -= _items.remove(oldest)!.length;
    }
    return data;
  }
}

/// A photo of the shelf. [width] limits the decoded size for thumbnails.
class MediaImage extends StatelessWidget {
  const MediaImage(this.repo, this.book, this.media, {super.key, this.fit = BoxFit.cover, this.width});
  final ShelfRepository repo;
  final String book;
  final MediaRef media;
  final BoxFit fit;
  final int? width;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: MediaCache.read(repo, book, media),
      builder: (context, snap) {
        if (snap.hasData) {
          return Image.memory(snap.data!,
              fit: fit, cacheWidth: width, gaplessPlayback: true, errorBuilder: (_, _, _) => const _Missing());
        }
        if (snap.hasError) return const _Missing();
        return const ColoredBox(color: GbColors.card2);
      },
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();
  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: GbColors.card2,
        child: Center(child: Icon(Icons.broken_image_outlined, color: GbColors.muted)),
      );
}

/// Full-screen photo with pinch zoom and double tap (viewer, "Photos with
/// zoom"). Swipe to the other photos of the same page.
class PhotoZoomScreen extends StatefulWidget {
  const PhotoZoomScreen({super.key, required this.repo, required this.book, required this.photos, this.initial = 0});
  final ShelfRepository repo;
  final String book;
  final List<MediaRef> photos;
  final int initial;

  @override
  State<PhotoZoomScreen> createState() => _PhotoZoomScreenState();
}

class _PhotoZoomScreenState extends State<PhotoZoomScreen> {
  late final _page = PageController(initialPage: widget.initial);
  late int _index = widget.initial;
  bool _zoomed = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => _ZoomPage(
            onZoom: (z) {
              if (z != _zoomed) setState(() => _zoomed = z);
            },
            child: MediaImage(widget.repo, widget.book, widget.photos[i], fit: BoxFit.contain),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
              const Spacer(),
              if (widget.photos.length > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                  child: Text('${_index + 1}/${widget.photos.length}', style: const TextStyle(color: Colors.white, fontSize: 13)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ZoomPage extends StatefulWidget {
  const _ZoomPage({required this.child, required this.onZoom});
  final Widget child;
  final void Function(bool zoomed) onZoom;

  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> with SingleTickerProviderStateMixin {
  final _t = TransformationController();
  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    _t.addListener(() => widget.onZoom(_t.value.getMaxScaleOnAxis() > 1.02));
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _doubleTap() {
    if (_t.value.getMaxScaleOnAxis() > 1.02) {
      _t.value = Matrix4.identity();
    } else {
      const s = 2.5;
      _t.value = Matrix4.identity()
        ..translateByDouble(-_tap.dx * (s - 1), -_tap.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, s, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _tap = d.localPosition,
      onDoubleTap: _doubleTap,
      child: InteractiveViewer(transformationController: _t, minScale: 1, maxScale: 6, child: Center(child: widget.child)),
    );
  }
}

/// The media slot of the viewer: one photo or video, or several to swipe
/// through, with the "1/2" badge and dots (boards `Viewer`, `ViewerVideo`).
class MediaSlot extends StatefulWidget {
  const MediaSlot({super.key, required this.repo, required this.book, required this.media});
  final ShelfRepository repo;
  final String book;
  final List<MediaRef> media;

  @override
  State<MediaSlot> createState() => _MediaSlotState();
}

class _MediaSlotState extends State<MediaSlot> {
  int _index = 0;

  List<MediaRef> get _photos => widget.media.where((m) => !m.isVideo).toList();

  void _zoom(MediaRef m) {
    final photos = _photos;
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PhotoZoomScreen(repo: widget.repo, book: widget.book, photos: photos, initial: photos.indexOf(m).clamp(0, photos.length - 1)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final media = widget.media;
    final current = media[_index.clamp(0, media.length - 1)];
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: AspectRatio(
          aspectRatio: 343 / 215,
          child: Stack(fit: StackFit.expand, children: [
            PageView.builder(
              itemCount: media.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final m = media[i];
                if (m.isVideo) {
                  return InlineVideo(key: ValueKey(widget.repo.mediaPath(widget.book, m)), repo: widget.repo, book: widget.book, media: m);
                }
                return GestureDetector(
                  onTap: () => _zoom(m),
                  child: MediaImage(widget.repo, widget.book, m, fit: BoxFit.cover, width: 1200),
                );
              },
            ),
            Positioned(
                top: 12,
                right: 12,
                child: _Badge(current.isVideo ? 'Video' : '${_index + 1}/${media.length}'),
              ),
            if (!current.isVideo)
              Positioned(
                left: 12,
                bottom: 12,
                child: Semantics(
                  button: true,
                  label: 'Zoom the photo',
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _zoom(current),
                      child: const SizedBox(width: 40, height: 40, child: Icon(Icons.fullscreen_rounded, color: Colors.white)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      if (media.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < media.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(color: i == _index ? a.main : GbColors.dashed, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
    ]);
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
      );
}

/// Local copy of a shelf video, so the player can open it as a file. Kept in
/// the app's cache folder (never in the shelf) and reused while it is current.
class VideoFiles {
  VideoFiles._();

  static Future<File> localFile(ShelfRepository repo, String book, MediaRef m) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/guidebook_video');
    await dir.create(recursive: true);
    final key = '${repo.shelfKey}|${repo.mediaPath(book, m)}'.hashCode.toUnsigned(32).toRadixString(16);
    final file = File('${dir.path}/$key.mp4');
    if (!await file.exists() || await file.length() == 0) {
      final tmp = File('${file.path}.part');
      await tmp.writeAsBytes(await repo.readMedia(book, m), flush: true);
      await tmp.rename(file.path);
    }
    return file;
  }
}

/// Builds the controller of a video. A test replaces it.
typedef VideoControllerFactory = Future<VideoPlayerController> Function(ShelfRepository repo, String book, MediaRef m);

Future<VideoPlayerController> _fileController(ShelfRepository repo, String book, MediaRef m) async =>
    VideoPlayerController.file(await VideoFiles.localFile(repo, book, m));

VideoControllerFactory videoControllerFactory = _fileController;

/// A video played inside the page (board `ViewerVideo`): play and pause,
/// progress with times, mute, full screen. No zoom.
class InlineVideo extends StatefulWidget {
  const InlineVideo({super.key, required this.repo, required this.book, required this.media});
  final ShelfRepository repo;
  final String book;
  final MediaRef media;

  @override
  State<InlineVideo> createState() => _InlineVideoState();
}

class _InlineVideoState extends State<InlineVideo> {
  VideoPlayerController? _c;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final c = await videoControllerFactory(widget.repo, widget.book, widget.media);
      await c.initialize();
      await c.setLooping(false);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_error != null) {
      return const ColoredBox(
        color: GbColors.card2,
        child: Center(child: Padding(padding: EdgeInsets.all(24), child: Text('This video cannot be played.', style: GbText.body, textAlign: TextAlign.center))),
      );
    }
    if (c == null) {
      return const ColoredBox(color: GbColors.card2, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    return VideoControls(controller: c, onFullscreen: () {
      Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(child: Stack(children: [
            Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoControls(controller: c, onFullscreen: null, fullscreen: true))),
            Positioned(
              top: 4,
              left: 4,
              child: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded, color: Colors.white), onPressed: () => Navigator.of(context).maybePop()),
            ),
          ])),
        ),
      ));
    });
  }
}

String _time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// The video and its controls over a dark scrim.
class VideoControls extends StatelessWidget {
  const VideoControls({super.key, required this.controller, required this.onFullscreen, this.fullscreen = false});
  final VideoPlayerController controller;
  final VoidCallback? onFullscreen;
  final bool fullscreen;

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, v, _) {
        final total = v.duration.inMilliseconds == 0 ? 1 : v.duration.inMilliseconds;
        final pos = v.position.inMilliseconds.clamp(0, total);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => v.isPlaying ? controller.pause() : controller.play(),
          child: Stack(fit: StackFit.expand, children: [
            ColoredBox(color: Colors.black, child: Center(child: AspectRatio(aspectRatio: v.aspectRatio == 0 ? 16 / 9 : v.aspectRatio, child: VideoPlayer(controller)))),
            if (!v.isPlaying)
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                ),
              ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 4,
              child: Row(children: [
                Text(_time(v.position), style: const TextStyle(color: Colors.white, fontSize: 12)),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        activeTrackColor: a.main,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: a.main,
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6)),
                    child: Slider(
                      value: pos.toDouble(),
                      max: total.toDouble(),
                      onChanged: (x) => controller.seekTo(Duration(milliseconds: x.round())),
                    ),
                  ),
                ),
                Text(_time(v.duration), style: const TextStyle(color: Colors.white, fontSize: 12)),
                IconButton(
                  tooltip: v.volume == 0 ? 'Unmute' : 'Mute',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(v.volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20),
                  onPressed: () => controller.setVolume(v.volume == 0 ? 1 : 0),
                ),
                if (onFullscreen != null)
                  IconButton(
                    tooltip: 'Full screen',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 22),
                    onPressed: onFullscreen,
                  ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
