import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/top_bars.dart';
import '../../../data/data.dart';
import '../../viewer/media_widgets.dart';
import 'strokes.dart';

/// Draw on a photo (board `Annotate`). Saving replaces the picture file with
/// the drawn one; the original and the strokes stay in the app's private
/// storage so the drawing can be opened and changed again (FORMAT.md section 8).
class AnnotateScreen extends StatefulWidget {
  const AnnotateScreen({super.key, required this.repo, required this.book, required this.media});
  final ShelfRepository repo;
  final String book;
  final MediaRef media;

  @override
  State<AnnotateScreen> createState() => _AnnotateState();
}

class _AnnotateState extends State<AnnotateScreen> {
  static const _colors = [Color(0xFFFFD25E), Color(0xFFF08A80), Color(0xFF86D4F6), Color(0xFFF1EFE8)];

  ui.Image? _image;
  Uint8List? _original;
  String? _error;
  final List<Stroke> _strokes = [];
  final List<Stroke> _redo = [];
  Stroke? _live;
  DrawTool _tool = DrawTool.pen;
  Color _color = _colors.first;
  double _size = 0.5; // slider 0..1
  bool _dirty = false;
  bool _saving = false;
  Offset? _start;

  double get _width => 0.003 + _size * 0.02;
  bool get _png => widget.media.path.toLowerCase().endsWith('.png');
  ShelfRepository get _repo => widget.repo;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final stored = await _repo.drawings.original(_repo.shelfKey, widget.book, widget.media.path);
      final current = await _repo.readMedia(widget.book, widget.media);
      _original = stored ?? current;
      final codec = await ui.instantiateImageCodec(_original!);
      final frame = await codec.getNextFrame();
      final strokes = strokesFromJson(await _repo.drawings.strokes(_repo.shelfKey, widget.book, widget.media.path));
      if (!mounted) return;
      setState(() {
        _image = frame.image;
        _strokes.addAll(strokes);
      });
    } catch (e) {
      if (mounted) setState(() => _error = "This picture can't be opened for drawing.");
    }
  }

  Offset _norm(Offset local, Size box) => Offset((local.dx / box.width).clamp(0.0, 1.0), (local.dy / box.height).clamp(0.0, 1.0));

  void _down(Offset p, Size box) {
    final n = _norm(p, box);
    if (_tool == DrawTool.erase) return _erase(n);
    if (_tool == DrawTool.text) return;
    _start = n;
    setState(() => _live = Stroke(tool: _tool, color: _color.toARGB32(), size: _width, points: [n]));
  }

  void _move(Offset p, Size box) {
    final n = _norm(p, box);
    if (_tool == DrawTool.erase) return _erase(n);
    final live = _live;
    if (live == null) return;
    setState(() {
      if (_tool == DrawTool.pen) {
        live.points.add(n);
      } else {
        live.points = [_start!, n];
      }
    });
  }

  void _up() {
    final live = _live;
    if (live == null) return;
    // A tap with a shape tool makes nothing; with the pen it makes a dot.
    final tiny = live.points.length < 2 && live.tool != DrawTool.pen;
    setState(() {
      if (!tiny) {
        _strokes.add(live);
        _redo.clear();
        _dirty = true;
      }
      _live = null;
    });
  }

  void _erase(Offset n) {
    final aspect = _image!.width / _image!.height;
    final i = _strokes.lastIndexWhere((s) => strokeNear(s, n, 0.03, aspect));
    if (i < 0) return;
    setState(() {
      _strokes.removeAt(i);
      _dirty = true;
    });
  }

  Future<void> _tapText(Offset p, Size box) async {
    if (_tool != DrawTool.text) return;
    final text = await _askText();
    if (text == null || text.trim().isEmpty) return;
    setState(() {
      _strokes.add(Stroke(tool: DrawTool.text, color: _color.toARGB32(), size: _width, points: [_norm(p, box)], text: text.trim()));
      _redo.clear();
      _dirty = true;
    });
  }

  Future<String?> _askText() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierColor: GbColors.backdrop.withValues(alpha: 0.85),
      builder: (ctx) => Dialog(
        backgroundColor: GbColors.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Add text', style: GbText.formTitle),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              autofocus: true,
              style: const TextStyle(fontSize: 16, color: GbColors.text),
              cursorColor: ctx.accent.main,
              onSubmitted: (v) => Navigator.of(ctx).pop(v),
              decoration: InputDecoration(
                hintText: 'For example Paste the URL here',
                hintStyle: const TextStyle(color: GbColors.muted),
                filled: true,
                fillColor: GbColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: const Text('Add'))),
            ]),
          ]),
        ),
      ),
    );
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() {
      _redo.add(_strokes.removeLast());
      _dirty = true;
    });
  }

  void _redoOne() {
    if (_redo.isEmpty) return;
    setState(() => _strokes.add(_redo.removeLast()));
  }

  Future<void> _save() async {
    final image = _image;
    if (image == null || _saving) return;
    setState(() => _saving = true);
    final key = _repo.shelfKey;
    try {
      if (_strokes.isEmpty) {
        // Nothing drawn: the picture goes back to the original.
        await _repo.replaceMedia(widget.book, widget.media.path, _original!);
        await _repo.drawings.delete(key, widget.book, widget.media.path);
      } else {
        final bytes = await renderDrawing(image, _strokes, png: _png);
        await _repo.replaceMedia(widget.book, widget.media.path, bytes);
        await _repo.drawings.save(key, widget.book, widget.media.path, original: _original!, strokes: strokesToJson(_strokes));
      }
      MediaCache.invalidate(_repo, widget.book, widget.media);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't save the drawing.")));
      }
    }
  }

  Future<void> _close() async {
    if (!_dirty || await showDiscardDialog(context)) {
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            FormTopBar(title: 'Draw on image', onClose: _close),
            Expanded(child: _error != null ? Center(child: Text(_error!, style: GbText.body)) : _canvas()),
            _tools(a),
            const Divider(height: 1, color: GbColors.divider),
            Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: SavePill(onPressed: _image == null || _saving ? null : _save)),
          ]),
        ),
      ),
    );
  }

  Widget _canvas() {
    final image = _image;
    if (image == null) return const Center(child: CircularProgressIndicator());
    final ratio = image.width / image.height;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Center(
        child: AspectRatio(
          aspectRatio: ratio,
          child: LayoutBuilder(builder: (context, c) {
            final box = Size(c.maxWidth, c.maxHeight);
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                key: const Key('draw-canvas'),
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _down(d.localPosition, box),
                onPanUpdate: (d) => _move(d.localPosition, box),
                onPanEnd: (_) => _up(),
                onTapUp: (d) {
                  if (_tool == DrawTool.text) {
                    _tapText(d.localPosition, box);
                  } else if (_tool == DrawTool.erase) {
                    _erase(_norm(d.localPosition, box));
                  } else if (_tool == DrawTool.pen) {
                    setState(() {
                      _strokes.add(Stroke(tool: DrawTool.pen, color: _color.toARGB32(), size: _width, points: [_norm(d.localPosition, box)]));
                      _redo.clear();
                      _dirty = true;
                    });
                  }
                },
                child: Stack(fit: StackFit.expand, children: [
                  RawImage(image: image, fit: BoxFit.fill),
                  CustomPaint(painter: StrokePainter([..._strokes, ?_live])),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _tools(GbAccent a) {
    Widget tool(DrawTool t, IconData icon, String label) {
      final on = _tool == t;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Semantics(
            button: true,
            selected: on,
            label: label,
            child: InkWell(
              key: Key('tool-${t.name}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _tool = t),
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: on ? a.done : GbColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: on ? a.main : Colors.transparent, width: 1.5),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 20, color: on ? a.main : GbColors.text),
                  const SizedBox(height: 2),
                  Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: on ? a.main : GbColors.muted)),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 4, 13, 8),
      child: Column(children: [
        Row(children: [
          tool(DrawTool.pen, Icons.edit_outlined, 'Pen'),
          tool(DrawTool.arrow, Icons.north_east_rounded, 'Arrow'),
          tool(DrawTool.circle, Icons.circle_outlined, 'Circle'),
          tool(DrawTool.box, Icons.crop_square_rounded, 'Box'),
          tool(DrawTool.text, Icons.title_rounded, 'Text'),
          tool(DrawTool.erase, Icons.auto_fix_normal_outlined, 'Erase'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          const SizedBox(width: 3),
          for (final c in _colors)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                key: Key('color-${c.toARGB32().toRadixString(16)}'),
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _color == c ? GbColors.text : Colors.transparent, width: 2.5)),
                ),
              ),
            ),
          const Spacer(),
          GbIconButton(icon: Icons.undo_rounded, label: 'Undo', onPressed: _strokes.isEmpty ? null : _undo),
          const SizedBox(width: 8),
          GbIconButton(icon: Icons.redo_rounded, label: 'Redo', onPressed: _redo.isEmpty ? null : _redoOne),
        ]),
        Row(children: [
          const SizedBox(width: 4),
          const Text('Size', style: GbText.rowSub),
          Expanded(child: Slider(value: _size, onChanged: (v) => setState(() => _size = v), activeColor: a.main, inactiveColor: GbColors.card2)),
        ]),
      ]),
    );
  }
}
