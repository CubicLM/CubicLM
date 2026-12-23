import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/documents/doc_models.dart';
import '../../services/documents/pdf_ops.dart';
import '../../utils/export_file.dart';
import 'doc_catalog.dart';
import 'documents_home_view.dart';

const double _dpi = 120.0;

class PdfEditorScreen extends StatefulWidget {
  final DocToolSpec tool;
  const PdfEditorScreen({super.key, required this.tool});

  @override
  State<PdfEditorScreen> createState() => _PdfEditorScreenState();
}

class _PdfEditorScreenState extends State<PdfEditorScreen> {
  DocFile? _file;
  List<Uint8List> _renders = [];
  List<ui.Size> _dims = [];
  List<int> _rotations = [];
  final Map<int, List<EditShape>> _shapes = {};
  double _displayScale = 1;
  int _page = 0;
  EditKind _tool = EditKind.text;
  int _color = 0xffef4444;
  List<double>? _draft;
  bool _busy = false;
  String _error = '';
  Uint8List? _result;
  final _password = TextEditingController();
  final _colors = const [
    0xffef4444,
    0xfff59e0b,
    0xff22c55e,
    0xff3b82f6,
    0xffa855f7,
    0xff111827,
  ];

  bool get _redact => widget.tool.id == 'redact_pdf';

  @override
  void initState() {
    super.initState();
    if (_redact) _tool = EditKind.redact;
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// Gestures arrive in display pixels; shapes are stored in render pixels
  /// at [_dpi] so `applyEdits` places them at the same page coordinates.
  double _render(double displayPx) => displayPx / _displayScale;

  Future<void> _pick() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    var bytes = res?.files.first.bytes;
    if ((bytes == null || bytes.isEmpty) && res?.files.first.path != null) {
      try {
        bytes = await File(res!.files.first.path!).readAsBytes();
      } catch (_) {}
    }
    if (bytes == null || bytes.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
      _result = null;
      _file = DocFile(name: res!.files.first.name, bytes: bytes!);
    });
    try {
      final pw = _password.text.isEmpty ? null : _password.text;
      final rotations = await PdfOps.pageRotations(bytes, password: pw);
      final pngs = await PdfOps.rasterPages(bytes, dpi: _dpi, password: pw);
      final dims = <ui.Size>[];
      for (final png in pngs) {
        final im = img.decodeImage(png);
        if (im == null) return;
        dims.add(ui.Size(im.width.toDouble(), im.height.toDouble()));
      }
      if (!mounted) return;
      setState(() {
        _rotations = rotations;
        _renders = pngs;
        _dims = dims;
        _page = 0;
        _shapes.clear();
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _busy = false;
      });
    }
  }

  final Map<int, List<EditShape>> _redoShapes = {};

  Future<void> _addText([Offset? tapPosition]) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DocInk.of(context).panel,
        title: Text('Add text',
            style: GoogleFonts.plusJakartaSans(fontSize: 13, color: DocInk.of(context).text)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          style: GoogleFonts.plusJakartaSans(fontSize: 12, color: DocInk.of(context).text),
          decoration: const InputDecoration(hintText: 'Type text…'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || controller.text.trim().isEmpty) return;
    final text = controller.text.trim();
    final dim = _dims[_page];
    final x = tapPosition != null ? _render(tapPosition.dx) : dim.width * 0.12;
    final y = tapPosition != null ? _render(tapPosition.dy) : dim.height * 0.12;
    EditShape shape;
    if (_rotations[_page] != 0) {
      final png = await _textToPng(text, _color);
      final w = (png.$2 * 1.0).clamp(60.0, dim.width * 0.8);
      final h = png.$3 * w / png.$2;
      shape = EditShape(
        kind: EditKind.image,
        points: [x, y, x + w, y + h],
        color: _color,
        image: png.$1,
      );
    } else {
      shape = EditShape(
        kind: EditKind.text,
        text: text,
        points: [x, y, x + dim.width * 0.5, y + 30],
        color: _color,
      );
    }
    setState(() {
      (_shapes[_page] ??= <EditShape>[]).add(shape);
      (_redoShapes[_page] ??= <EditShape>[]).clear();
      _result = null;
    });
  }

  Future<(Uint8List, double, double)> _textToPng(String text, int color) async {
    final style = TextStyle(
      color: ui.Color(color),
      fontFamily: 'monospace',
      fontSize: 22,
    );
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 6,
    )..layout(maxWidth: 700);
    final w = tp.width.ceil().clamp(20, 700).toDouble();
    final h = tp.height.ceil().clamp(20, 300).toDouble();
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    tp.paint(canvas, ui.Offset.zero);
    final picture = rec.endRecording();
    final image = await picture.toImage(w.ceil(), h.ceil());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return (data!.buffer.asUint8List(), w, h);
  }

  void _onPanStart(DragStartDetails d) {
    if (_tool == EditKind.text) return;
    final x = _render(d.localPosition.dx);
    final y = _render(d.localPosition.dy);
    _draft = [x, y, x, y];
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_draft == null) return;
    final x = _render(d.localPosition.dx);
    final y = _render(d.localPosition.dy);
    if (_tool == EditKind.pen || _tool == EditKind.highlight) {
      final lastX = _draft![_draft!.length - 2];
      final lastY = _draft![_draft!.length - 1];
      if ((x - lastX).abs() + (y - lastY).abs() < 3 / _displayScale) return;
      _draft!.add(x);
      _draft!.add(y);
    } else {
      _draft![2] = x;
      _draft![3] = y;
    }
    setState(() {});
  }

  void _onPanEnd(DragEndDetails _) {
    if (_draft == null) return;
    final shape = EditShape(
      kind: _tool,
      points: List.of(_draft!),
      color: _color,
      strokeWidth: _tool == EditKind.highlight ? 18 : 3,
    );
    _draft = null;
    setState(() {
      (_shapes[_page] ??= <EditShape>[]).add(shape);
      _result = null;
    });
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final password = _password.text.isEmpty ? null : _password.text;
      final out = _redact
          ? await PdfOps.redactAreas(
              file.bytes,
              _shapes,
              dpi: _dpi,
              password: password,
            )
          : await PdfOps.applyEdits(
              file.bytes,
              _shapes,
              dpi: _dpi,
              password: password,
            );
      if (!mounted) return;
      setState(() {
        _result = out;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => DocShell(
        title: _redact ? 'Redact PDF' : 'Edit PDF',
        actions: [
          if (_result != null)
            IconButton(
              tooltip: 'Save output',
              icon: const Icon(LucideIcons.download, size: 18),
              onPressed: () => ExportFile.saveBytes(
                bytes: _result!,
                fileName:
                    '${_file?.stem ?? 'document'}-${_redact ? 'redacted' : 'edited'}.pdf',
                mimeType: 'application/pdf',
              ),
            ),
        ],
        body: _file == null ? _pickView() : _editor(),
      );

  Widget _pickView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.fileText, size: 44, color: DocInk.of(context).cyan),
              const SizedBox(height: 14),
              DocHint(_redact
                  ? 'Choose a PDF, then drag black boxes over the content to remove. Saving rasterizes affected pages, so hidden text cannot be recovered.'
                  : 'Choose a PDF, then tap the page to place text or drag to draw.'),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: DocInk.of(context).green),
                onPressed: _pick,
                child: const Text('Choose PDF'),
              ),
            ],
          ),
        ),
      );

  Widget _editor() => Column(
        children: [
          _toolbar(),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: DocHint(_error, color: DocInk.of(context).red),
            ),
          Expanded(
            child: _busy
                ? Center(
                    child: CircularProgressIndicator(color: DocInk.of(context).green))
                : _canvas(),
          ),
          _pageBar(),
        ],
      );

  Widget _toolbar() => Container(
        color: DocInk.of(context).panel,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final e in _redact
                  ? <(EditKind, IconData, String)>[
                      (EditKind.redact, LucideIcons.eraser, 'Redact'),
                    ]
                  : <(EditKind, IconData, String)>[
                      (EditKind.text, LucideIcons.type, 'Text'),
                      (EditKind.rect, LucideIcons.square, 'Rect'),
                      (EditKind.ellipse, LucideIcons.circle, 'Ellipse'),
                      (EditKind.line, LucideIcons.minus, 'Line'),
                      (EditKind.pen, LucideIcons.penTool, 'Pen'),
                      (EditKind.highlight, LucideIcons.highlighter, 'Highlight'),
                    ])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    tooltip: e.$3,
                    icon: Icon(e.$2, size: 17),
                    color: _tool == e.$1 ? DocInk.of(context).green : DocInk.of(context).muted,
                    onPressed: () => setState(() => _tool = e.$1),
                  ),
                ),
              if (!_redact) ...[
                VerticalDivider(color: DocInk.of(context).border, width: 12),
                for (final c in _colors)
                  GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 20,
                      height: 20,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: ui.Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == c ? DocInk.of(context).text : DocInk.of(context).border,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                VerticalDivider(color: DocInk.of(context).border, width: 12),
              ],
              IconButton(
                tooltip: 'Undo',
                icon: const Icon(LucideIcons.undo2, size: 17),
                color: DocInk.of(context).text,
                onPressed: () {
                  final list = _shapes[_page];
                  if (list != null && list.isNotEmpty) {
                    setState(() {
                      final removed = list.removeLast();
                      (_redoShapes[_page] ??= <EditShape>[]).add(removed);
                      _result = null;
                    });
                  }
                },
              ),
              IconButton(
                tooltip: 'Redo',
                icon: const Icon(LucideIcons.redo2, size: 17),
                color: DocInk.of(context).text,
                onPressed: () {
                  final redoList = _redoShapes[_page];
                  if (redoList != null && redoList.isNotEmpty) {
                    setState(() {
                      final item = redoList.removeLast();
                      (_shapes[_page] ??= <EditShape>[]).add(item);
                      _result = null;
                    });
                  }
                },
              ),
              IconButton(
                tooltip: 'Clear page',
                icon: const Icon(LucideIcons.eraser, size: 17),
                color: DocInk.of(context).text,
                onPressed: () => setState(() {
                      _shapes[_page] = [];
                      _redoShapes[_page] = [];
                      _result = null;
                    }),
              ),
              IconButton(
                tooltip: 'Save',
                icon: const Icon(LucideIcons.check, size: 18),
                color: DocInk.of(context).green,
                onPressed: _save,
              ),
            ],
          ),
        ),
      );

  Widget _canvas() {
    if (_renders.isEmpty) {
      return const Center(child: DocHint('No pages rendered.'));
    }
    final dim = _dims[_page];
    return LayoutBuilder(builder: (context, cons) {
      final scale = (cons.maxWidth - 24) / dim.width;
      final h = dim.height * scale;
      final maxH = (cons.maxHeight - 16).clamp(100.0, double.infinity);
      final finalScale = h > maxH ? maxH / dim.height : scale;
      _displayScale = finalScale;
      final w = dim.width * finalScale;
      final hh = dim.height * finalScale;
      return InteractiveViewer(
        minScale: 0.8,
        maxScale: 4.0,
        child: Center(
          child: GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            onTapDown: (details) {
              if (_tool == EditKind.text) {
                _addText(details.localPosition);
              }
            },
            child: Container(
              width: w,
              height: hh,
              decoration: BoxDecoration(
                border: Border.all(color: DocInk.of(context).border),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 16)
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(_renders[_page], fit: BoxFit.fill),
                  CustomPaint(
                    painter: _ShapePainter(
                      _shapes[_page] ?? const [],
                      _draft,
                      _color,
                      finalScale,
                      _tool,
                    ),
                  ),
                  for (final shape in _shapes[_page] ?? const <EditShape>[])
                    if (shape.kind == EditKind.image && shape.image != null)
                      Positioned(
                        left: shape.points[0] * finalScale,
                        top: shape.points[1] * finalScale,
                        width: (shape.points[2] - shape.points[0]) * finalScale,
                        height:
                            (shape.points[3] - shape.points[1]) * finalScale,
                        child: Image.memory(shape.image!, fit: BoxFit.fill),
                      ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _pageBar() => Container(
        color: DocInk.of(context).panel,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: SizedBox(
          height: 58,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _renders.length,
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => setState(() => _page = i),
              child: Container(
                width: 46,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: i == _page ? DocInk.of(context).green : DocInk.of(context).border,
                    width: i == _page ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Image.memory(_renders[i], fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      );
}

class _ShapePainter extends CustomPainter {
  final List<EditShape> shapes;
  final List<double>? draft;
  final int color;
  final double scale;
  final EditKind draftKind;

  _ShapePainter(
      this.shapes, this.draft, this.color, this.scale, this.draftKind);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in shapes) {
      _draw(canvas, s, false);
    }
    if (draft != null && draft!.length >= 4) {
      _draw(
          canvas,
          EditShape(
              kind: draftKind, points: draft!, color: color, strokeWidth: 3),
          true);
    }
  }

  void _draw(Canvas canvas, EditShape s, bool isDraft) {
    final paint = Paint()
      ..color = ui.Color(s.color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.strokeWidth * scale
      ..strokeCap = StrokeCap.round;
    if (s.kind == EditKind.highlight) {
      paint.color = ui.Color(s.color).withValues(alpha: 0.35);
      paint.strokeWidth = (s.strokeWidth * scale).clamp(6.0, 60.0);
    }
    if (s.kind == EditKind.image) {
      // Rendered later through an overlay in the widget tree.
      return;
    }
    if (s.kind == EditKind.text) {
      final tp = TextPainter(
        text: TextSpan(
            text: s.text,
            style: TextStyle(
                color: ui.Color(s.color), fontSize: s.fontSize * scale)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, ui.Offset(s.points[0] * scale, s.points[1] * scale));
      return;
    }
    final pts = <ui.Offset>[];
    for (var i = 0; i + 1 < s.points.length; i += 2) {
      pts.add(ui.Offset(s.points[i] * scale, s.points[i + 1] * scale));
    }
    if (pts.isEmpty) return;
    if (s.kind == EditKind.redact) {
      paint
        ..style = PaintingStyle.fill
        ..color = const ui.Color(0xFF000000);
      canvas.drawRect(Rect.fromPoints(pts.first, pts.last), paint);
      return;
    }
    if (s.kind == EditKind.rect || s.kind == EditKind.ellipse) {
      final r = Rect.fromPoints(pts.first, pts.last);
      if (s.kind == EditKind.rect) {
        canvas.drawRect(r, paint);
      } else {
        canvas.drawOval(r, paint);
      }
    } else if (pts.length == 2) {
      canvas.drawLine(pts.first, pts.last, paint);
    } else {
      canvas.drawPoints(ui.PointMode.polygon, pts, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ShapePainter old) =>
      old.shapes != shapes || old.draft != draft || old.color != color;
}
