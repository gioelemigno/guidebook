import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../app/media_picker.dart';

enum DrawTool { pen, arrow, circle, box, text, erase }

/// One mark on a photo. Positions are fractions of the picture (0..1), sizes
/// are fractions of its width, so the strokes fit the picture at any size.
class Stroke {
  Stroke({required this.tool, required this.color, required this.size, required this.points, this.text = ''});
  final DrawTool tool;
  final int color;

  /// Line width as a fraction of the picture width (text: a quarter of the letter height).
  final double size;

  /// Pen: every point. Arrow, circle, box: the two corners. Text: the anchor.
  List<Offset> points;
  final String text;

  Map<String, Object> toJson() => {
        't': tool.name,
        'c': color,
        's': size,
        'p': [for (final p in points) ...[p.dx, p.dy]],
        if (text.isNotEmpty) 'x': text,
      };

  static Stroke? fromJson(Object? j) {
    if (j is! Map) return null;
    final tool = DrawTool.values.where((t) => t.name == j['t']).firstOrNull;
    final raw = j['p'];
    if (tool == null || raw is! List || raw.length < 2) return null;
    final pts = <Offset>[
      for (var i = 0; i + 1 < raw.length; i += 2) Offset((raw[i] as num).toDouble(), (raw[i + 1] as num).toDouble())
    ];
    return Stroke(
      tool: tool,
      color: (j['c'] as num?)?.toInt() ?? 0xFFFFD25E,
      size: (j['s'] as num?)?.toDouble() ?? 0.008,
      points: pts,
      text: (j['x'] as String?) ?? '',
    );
  }
}

/// The strokes file kept next to the original photo (private storage).
String strokesToJson(List<Stroke> s) => jsonEncode({'v': 1, 'strokes': [for (final x in s) x.toJson()]});

List<Stroke> strokesFromJson(String? text) {
  if (text == null || text.isEmpty) return [];
  try {
    final j = jsonDecode(text);
    final list = j is Map ? j['strokes'] : null;
    if (list is! List) return [];
    return [for (final e in list) ?Stroke.fromJson(e)];
  } catch (_) {
    return [];
  }
}

/// Draws the strokes over a picture of [size] (the picture itself is drawn by
/// the caller). Used on screen and for the saved picture.
class StrokePainter extends CustomPainter {
  StrokePainter(this.strokes);
  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) => paintStrokes(canvas, size, strokes);

  @override
  bool shouldRepaint(StrokePainter old) => true;
}

void paintStrokes(Canvas canvas, Size size, List<Stroke> strokes) {
  for (final s in strokes) {
    final w = math.max(1.5, s.size * size.width);
    final paint = Paint()
      ..color = Color(s.color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset at(int i) => Offset(s.points[i].dx * size.width, s.points[i].dy * size.height);
    switch (s.tool) {
      case DrawTool.pen:
        if (s.points.length == 1) {
          canvas.drawCircle(at(0), w / 2, paint..style = PaintingStyle.fill);
        } else {
          final path = Path()..moveTo(at(0).dx, at(0).dy);
          for (var i = 1; i < s.points.length; i++) {
            path.lineTo(at(i).dx, at(i).dy);
          }
          canvas.drawPath(path, paint);
        }
      case DrawTool.arrow:
        if (s.points.length < 2) break;
        final a = at(0), b = at(1);
        canvas.drawLine(a, b, paint);
        final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
        final head = w * 4.5;
        for (final d in [math.pi * 0.85, -math.pi * 0.85]) {
          canvas.drawLine(b, b + Offset(math.cos(angle + d), math.sin(angle + d)) * head, paint);
        }
      case DrawTool.circle:
        if (s.points.length < 2) break;
        canvas.drawOval(Rect.fromPoints(at(0), at(1)), paint);
      case DrawTool.box:
        if (s.points.length < 2) break;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromPoints(at(0), at(1)), Radius.circular(w)), paint);
      case DrawTool.text:
        final tp = TextPainter(
          text: TextSpan(
            text: s.text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              fontSize: s.size * size.width * 4.5,
              color: Color(s.color),
              shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width * 0.9);
        tp.paint(canvas, at(0));
      case DrawTool.erase:
        break;
    }
  }
}

/// Where a stroke can be hit, for the eraser: distance in picture fractions.
bool strokeNear(Stroke s, Offset p, double radius, double aspect) {
  // aspect = width / height, so distances are measured in the same unit in x and y.
  Offset n(Offset o) => Offset(o.dx * aspect, o.dy);
  final q = n(p);
  double segment(Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    final t = len2 == 0 ? 0.0 : (((q - a).dx * ab.dx + (q - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
    return (q - (a + ab * t)).distance;
  }

  final pts = [for (final o in s.points) n(o)];
  switch (s.tool) {
    case DrawTool.pen:
      if (pts.length == 1) return (q - pts.first).distance <= radius;
      for (var i = 0; i + 1 < pts.length; i++) {
        if (segment(pts[i], pts[i + 1]) <= radius) return true;
      }
      return false;
    case DrawTool.arrow:
      return pts.length > 1 && segment(pts[0], pts[1]) <= radius;
    case DrawTool.circle:
    case DrawTool.box:
      if (pts.length < 2) return false;
      final r = Rect.fromPoints(pts[0], pts[1]);
      return r.inflate(radius).contains(q) && !r.deflate(radius).contains(q);
    case DrawTool.text:
      final h = s.size * aspect * 4.5; // letter height in the same unit
      final w = s.text.length * h * 0.6;
      return Rect.fromLTWH(pts[0].dx, pts[0].dy, w, h * 1.3).inflate(radius).contains(q);
    case DrawTool.erase:
      return false;
  }
}

/// Picture with the strokes on it, as file bytes (JPEG or PNG, like the file it replaces).
Future<Uint8List> renderDrawing(ui.Image image, List<Stroke> strokes, {required bool png}) async {
  final size = Size(image.width.toDouble(), image.height.toDouble());
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawImage(image, Offset.zero, Paint());
  paintStrokes(canvas, size, strokes);
  final out = await rec.endRecording().toImage(image.width, image.height);
  if (png) {
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
  final raw = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  return rgbaToJpeg(raw!.buffer.asUint8List(), image.width, image.height);
}
