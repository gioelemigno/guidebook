import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';
import '../common/shelf_look.dart';

/// The row of book spines drawn on a Library card: one spine per book in the
/// shelf accent, then one per handbook in blue, standing on a thin shelf line.
class ShelfSpines extends StatelessWidget {
  const ShelfSpines({super.key, required this.books, required this.accent});
  final List<BookSummary> books;
  final GbAccent accent;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 64, width: double.infinity, child: CustomPaint(painter: _SpinePainter(books, accent)));
}

class _SpinePainter extends CustomPainter {
  _SpinePainter(this.books, this.accent);
  final List<BookSummary> books;
  final GbAccent accent;

  static int _h(String s) => s.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0x7fffffff);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 22.0, gap = 4.0, line = 5.0;
    final base = size.height - line;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, base, size.width, line), const Radius.circular(3)),
        Paint()..color = GbColors.divider);
    final ordered = [...books.where((b) => !b.handbook), ...books.where((b) => b.handbook)];
    var x = 0.0;
    var prevHandbook = false;
    var i = 0;
    for (final b in ordered) {
      if (x + w > size.width) break;
      if (b.handbook && !prevHandbook && x > 0) x += 8;
      prevHandbook = b.handbook;
      final h = 30 + (_h(b.name) % 24).toDouble();
      final base0 = b.handbook ? GbColors.handbookSpine : accent.main;
      final color = (i++).isEven ? (b.handbook ? base0 : darker(base0, 0.12)) : (b.handbook ? const Color(0xFF5E9BE0) : base0);
      final r = RRect.fromRectAndCorners(Rect.fromLTWH(x, base - h, w, h),
          topLeft: const Radius.circular(3), topRight: const Radius.circular(3));
      canvas.drawRRect(r, Paint()..color = color);
      if (_h(b.name) % 2 == 0) {
        canvas.drawRect(Rect.fromLTWH(x, base - h * 0.62, w, 2), Paint()..color = darker(color, 0.12));
      }
      x += w + gap;
    }
  }

  @override
  bool shouldRepaint(_SpinePainter o) => o.books != books || o.accent != accent;
}
