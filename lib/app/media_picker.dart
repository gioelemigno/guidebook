import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

/// A photo or video the reader chose, ready to be copied into a book.
class PickedMedia {
  PickedMedia({required this.name, required this.bytes, required this.isVideo, this.duration, this.ext});
  final String name;
  final Uint8List bytes;
  final bool isVideo;

  /// Length of a video (null for a photo or when it could not be read).
  final Duration? duration;

  /// File ending to use in the shelf (`jpg`, `png`, `mp4`).
  final String? ext;

  int get size => bytes.length;
}

/// Gallery and camera. The app uses [SystemMediaPicker]; tests use a fake.
abstract class MediaPicker {
  /// Photos and videos from the gallery.
  Future<List<PickedMedia>> gallery();

  /// One photo from the camera.
  Future<PickedMedia?> cameraPhoto();

  /// One video from the camera.
  Future<PickedMedia?> cameraVideo();
}

/// Longer or larger than this asks "Add this large video?" (FORMAT.md section 7).
const maxVideoDuration = Duration(minutes: 2);
const maxVideoBytes = 100 * 1024 * 1024;

bool isLargeVideo(PickedMedia m) =>
    m.isVideo && (m.size > maxVideoBytes || (m.duration ?? Duration.zero) > maxVideoDuration);

/// Android's gallery and camera through `image_picker`.
class SystemMediaPicker implements MediaPicker {
  final _picker = ImagePicker();

  @override
  Future<List<PickedMedia>> gallery() async {
    final files = await _picker.pickMultipleMedia();
    return [for (final f in files) ?await _read(f)];
  }

  @override
  Future<PickedMedia?> cameraPhoto() async {
    final f = await _picker.pickImage(source: ImageSource.camera);
    return f == null ? null : _read(f);
  }

  @override
  Future<PickedMedia?> cameraVideo() async {
    final f = await _picker.pickVideo(source: ImageSource.camera);
    return f == null ? null : _read(f);
  }

  static const _videoEndings = ['mp4', 'mov', 'm4v', '3gp', 'webm', 'mkv'];

  Future<PickedMedia?> _read(XFile f) async {
    final name = f.name;
    final dot = name.lastIndexOf('.');
    final ending = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    final isVideo = (f.mimeType ?? '').startsWith('video/') || _videoEndings.contains(ending);
    if (isVideo) {
      if (ending != 'mp4') return PickedMedia(name: name, bytes: Uint8List(0), isVideo: true, ext: ending);
      final duration = await _probe(f.path);
      return PickedMedia(name: name, bytes: await f.readAsBytes(), isVideo: true, duration: duration, ext: 'mp4');
    }
    final bytes = await f.readAsBytes();
    if (ending == 'jpg' || ending == 'jpeg') return PickedMedia(name: name, bytes: bytes, isVideo: false, ext: 'jpg');
    if (ending == 'png') return PickedMedia(name: name, bytes: bytes, isVideo: false, ext: 'png');
    // Anything else (webp, heic...) becomes a JPEG so every reader can open it.
    final jpeg = await toJpeg(bytes);
    return jpeg == null ? null : PickedMedia(name: name, bytes: jpeg, isVideo: false, ext: 'jpg');
  }

  Future<Duration?> _probe(String path) async {
    final c = VideoPlayerController.file(File(path));
    try {
      await c.initialize();
      return c.value.duration;
    } catch (_) {
      return null;
    } finally {
      await c.dispose();
    }
  }
}

/// Decodes any picture the phone can show and encodes it as JPEG.
Future<Uint8List?> toJpeg(Uint8List bytes, {int quality = 92}) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = frame.image.width, h = frame.image.height;
    if (data == null) return null;
    return rgbaToJpeg(data.buffer.asUint8List(), w, h, quality: quality);
  } catch (_) {
    return null;
  }
}

/// Encodes raw RGBA pixels as JPEG (pure Dart; fine for photo sizes).
Uint8List rgbaToJpeg(Uint8List rgba, int width, int height, {int quality = 92}) {
  final image = img.Image.fromBytes(width: width, height: height, bytes: rgba.buffer, numChannels: 4);
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}
