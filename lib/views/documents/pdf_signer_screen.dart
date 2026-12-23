import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/documents/doc_models.dart';
import '../../services/documents/pdf_ops.dart';
import '../../services/hive_service.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/export_file.dart';
import 'doc_catalog.dart';
import 'documents_home_view.dart';

const double _signDpi = 120.0;

class PdfSignerScreen extends StatefulWidget {
  final DocToolSpec tool;
  const PdfSignerScreen({super.key, required this.tool});

  @override
  State<PdfSignerScreen> createState() => _PdfSignerScreenState();
}

class _PdfSignerScreenState extends State<PdfSignerScreen> {
  DocFile? _pdf;
  final Map<int, ({Uint8List png, ui.Size dim})> _pageCache = {};
  Uint8List? _pagePng;
  ui.Size _pageDim = ui.Size.zero;
  double _displayScale = 1;
  int _pageCount = 0;
  int _page = 0;
  int _pageRequest = 0;
  final List<List<ui.Offset>> _strokes = [];
  List<ui.Offset>? _active;
  Uint8List? _signature;
  double _width = 180;
  bool _digital = false;
  Uint8List? _pfx;
  String _pfxName = '';
  final _pw = TextEditingController();
  final _pdfPw = TextEditingController();
  final _name = TextEditingController(text: 'Signed with CubicLM');
  final _reason = TextEditingController(text: 'Approved');
  final _location = TextEditingController();
  bool _busy = false;
  String _error = '';
  Uint8List? _result;

  @override
  void initState() {
    super.initState();
    _loadSavedSignature();
  }

  void _loadSavedSignature() {
    try {
      if (Get.isRegistered<HiveService>()) {
        final raw = Get.find<HiveService>().getSetting<String>('saved_signature_preset');
        if (raw != null && raw.isNotEmpty) {
          setState(() {
            _signature = base64Decode(raw);
          });
        }
      }
    } catch (_) {}
  }

  void _saveSignaturePreset() {
    if (_signature == null) return;
    try {
      if (Get.isRegistered<HiveService>()) {
        Get.find<HiveService>().setSetting('saved_signature_preset', base64Encode(_signature!));
        AppSnackbar.showTop('Preset Saved', 'Signature saved for 1-tap reuse', logHistory: false);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pw.dispose();
    _pdfPw.dispose();
    _name.dispose();
    _reason.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _loadPage(int index, {bool force = false}) async {
    final pdf = _pdf;
    if (pdf == null || index < 0 || index >= _pageCount) return;
    final cached = _pageCache[index];
    if (cached != null && !force) {
      setState(() {
        _page = index;
        _pagePng = cached.png;
        _pageDim = cached.dim;
        _result = null;
      });
      return;
    }
    final request = ++_pageRequest;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final pw = _pdfPw.text.isEmpty ? null : _pdfPw.text;
      final pngs = await PdfOps.rasterPages(
        pdf.bytes,
        pages: [index],
        dpi: _signDpi,
        password: pw,
      );
      final png = pngs.first;
      final im = img.decodeImage(png);
      if (im == null) {
        throw const DocException('This page could not be rendered.');
      }
      if (!mounted || request != _pageRequest) return;
      final dim = ui.Size(im.width.toDouble(), im.height.toDouble());
      _pageCache[index] = (png: png, dim: dim);
      while (_pageCache.length > 3) {
        final evict = _pageCache.keys.firstWhere((k) => k != index);
        _pageCache.remove(evict);
      }
      setState(() {
        _page = index;
        _pagePng = png;
        _pageDim = dim;
        _busy = false;
        _result = null;
      });
    } catch (e) {
      if (!mounted || request != _pageRequest) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _share(Uint8List bytes, String name) async {
    try {
      await Share.shareXFiles([
        XFile.fromData(bytes, name: name, mimeType: 'application/pdf')
      ]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', e.toString(), logHistory: false);
    }
  }

  Future<void> _pickPdf() async {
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
      _pdf = DocFile(name: res!.files.first.name, bytes: bytes!);
    });
    try {
      final pw = _pdfPw.text.isEmpty ? null : _pdfPw.text;
      final probed = await PdfOps.probe(bytes, password: pw);
      if (probed.$2) {
        throw const DocException(
            'This PDF is password-protected. Enter its password first.');
      }
      if (probed.$1 == 0) {
        throw const DocException('This PDF has no pages.');
      }
      if (!mounted) return;
      setState(() {
        _pageCount = probed.$1;
        _page = 0;
        _pagePng = null;
        _pageDim = ui.Size.zero;
        _pageCache.clear();
        _result = null;
        _busy = true;
      });
      await _loadPage(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DocException ? e.message : e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _pickPfx() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pfx', 'p12'],
    );
    var bytes = res?.files.first.bytes;
    if ((bytes == null || bytes.isEmpty) && res?.files.first.path != null) {
      try {
        bytes = await File(res!.files.first.path!).readAsBytes();
      } catch (_) {}
    }
    if (bytes == null || bytes.isEmpty) return;
    setState(() {
      _pfx = bytes;
      _pfxName = res!.files.first.name;
      _result = null;
    });
  }

  Future<Uint8List> _signaturePng() async {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final paint = ui.Paint()
      ..color = const ui.Color(0xFF111827)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    for (final stroke in [
      for (final s in _strokes) s,
      if (_active != null) _active!,
    ]) {
      for (var i = 1; i < stroke.length; i++) {
        canvas.drawLine(stroke[i - 1], stroke[i], paint);
      }
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.5, ui.Paint()..color = paint.color);
      }
    }
    const w = 400.0;
    const h = 140.0;
    final image = await rec.endRecording().toImage(w.ceil(), h.ceil());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  Future<void> _place(ui.Offset pixel) async {
    final pdf = _pdf;
    if (pdf == null || _busy) return;
    // Tap arrives in display pixels; signing needs pixels at [_signDpi].
    final x = pixel.dx / _displayScale;
    final y = pixel.dy / _displayScale;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final pw = _pdfPw.text.isEmpty ? null : _pdfPw.text;
      final Uint8List out;
      if (_digital) {
        if (_pfx == null) {
          throw const DocException('Choose a .pfx / .p12 digital ID first.');
        }
        out = await PdfOps.signDigitally(
          pdf.bytes,
          page: _page,
          pfx: _pfx!,
          pfxPassword: _pw.text,
          name: _name.text.isEmpty ? 'CubicLM signer' : _name.text,
          reason: _reason.text,
          location: _location.text,
          dx: x,
          dy: y,
          password: pw,
          dpi: _signDpi,
        );
      } else {
        if (_signature == null) {
          throw const DocException('Draw your signature first.');
        }
        out = await PdfOps.placeSignature(
          pdf.bytes,
          page: _page,
          png: _signature!,
          dx: x,
          dy: y,
          widthPx: _width,
          password: pw,
          dpi: _signDpi,
        );
      }
      if (!mounted) return;
      setState(() {
        _result = out;
        _busy = false;
      });
      AppSnackbar.showTop('Signed', 'Signature placed on page ${_page + 1}',
          logHistory: false);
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
        title: 'Sign PDF',
        actions: [
          if (_result != null)
            IconButton(
              tooltip: 'Save',
              icon: const Icon(LucideIcons.download, size: 18),
              onPressed: () => ExportFile.saveBytes(
                bytes: _result!,
                fileName: '${_pdf?.stem ?? 'document'}-signed.pdf',
                mimeType: 'application/pdf',
              ),
            ),
        ],
        body: _pdf == null ? _pickView() : _signView(),
      );

  Widget _pickView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.penTool, size: 44, color: DocInk.of(context).orange),
              const SizedBox(height: 12),
              const DocHint(
                  'Draw a handwritten signature or use a .pfx digital ID.'),
              const SizedBox(height: 14),
              TextField(
                controller: _pdfPw,
                obscureText: true,
                style: GoogleFonts.firaCode(fontSize: 12, color: DocInk.of(context).text),
                decoration: InputDecoration(
                  labelText: 'PDF password (optional)',
                  labelStyle: TextStyle(color: DocInk.of(context).muted),
                  enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: DocInk.of(context).border)),
                  focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: DocInk.of(context).green)),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: DocInk.of(context).green),
                onPressed: _pickPdf,
                child: const Text('Choose PDF'),
              ),
            ],
          ),
        ),
      );

  Widget _signView() => ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DocHint(_error, color: DocInk.of(context).red),
            ),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Draw')),
                    ButtonSegment(value: true, label: Text('Digital ID')),
                  ],
                  selected: {_digital},
                  onSelectionChanged: (s) => setState(() {
                        _digital = s.first;
                        _result = null;
                      }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_digital) _drawPad() else _digitalFields(),
          const SizedBox(height: 14),
          DocHint(
              'Tap the page where the signature should go — page ${_page + 1} of $_pageCount.'),
          const SizedBox(height: 8),
          _pageCanvas(),
          if (_result != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(LucideIcons.checkCircle2,
                    size: 15, color: DocInk.of(context).green),
                const SizedBox(width: 8),
                const Expanded(
                  child: DocHint('Signed PDF ready — use the download button.'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _share(_result!, '${_pdf!.stem}-signed.pdf'),
                  icon: const Icon(LucideIcons.share2, size: 14),
                  label: const Text('Share'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: DocInk.of(context).text,
                      side: BorderSide(color: DocInk.of(context).border),
                      textStyle: GoogleFonts.firaCode(fontSize: 11)),
                ),
              ],
            ),
          ],
        ],
      );

  Widget _drawPad() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: DocInk.of(context).raised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DocInk.of(context).border),
            ),
            child: GestureDetector(
              onPanStart: (d) {
                _active = [d.localPosition];
                setState(() {});
              },
              onPanUpdate: (d) {
                _active?.add(d.localPosition);
                setState(() {});
              },
              onPanEnd: (_) {
                if (_active != null) _strokes.add(_active!);
                _active = null;
                setState(() {});
              },
              child: CustomPaint(
                  painter:
                      _StrokePainter(_strokes, _active, DocInk.of(context))),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                        _strokes.clear();
                        _result = null;
                      }),
                  icon: const Icon(LucideIcons.eraser, size: 14),
                  label: const Text('Clear'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: DocInk.of(context).text,
                      side: BorderSide(color: DocInk.of(context).border),
                      textStyle: GoogleFonts.firaCode(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: DocInk.of(context).orange,
                      foregroundColor: DocInk.of(context).bg),
                  onPressed: () async {
                    final bytes = await _signaturePng();
                    if (mounted) {
                      setState(() {
                        _signature = bytes;
                        _result = null;
                      });
                    }
                  },
                  icon: const Icon(LucideIcons.check, size: 14),
                  label: const Text('Use signature'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: DocHint(_signature == null
                    ? 'Draw above, then tap Use signature.'
                    : 'Signature captured. Tap page below to place.'),
              ),
              if (_signature != null)
                TextButton.icon(
                  onPressed: _saveSignaturePreset,
                  icon: Icon(LucideIcons.save, size: 12, color: DocInk.of(context).cyan),
                  label: Text('Save Preset', style: GoogleFonts.firaCode(fontSize: 10.5, color: DocInk.of(context).cyan)),
                ),
            ],
          ),
          Row(
            children: [
              const DocHint('Width'),
              Expanded(
                child: Slider(
                  value: _width,
                  min: 100,
                  max: 320,
                  divisions: 11,
                  activeColor: DocInk.of(context).orange,
                  onChanged: (v) => setState(() {
                        _width = v;
                        _result = null;
                      }),
                ),
              ),
              Text('${_width.round()}px',
                  style:
                      GoogleFonts.firaCode(fontSize: 10, color: DocInk.of(context).muted)),
            ],
          ),
        ],
      );

  Widget _digitalFields() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _pickPfx,
            icon: const Icon(LucideIcons.key, size: 14),
            label: Text(_pfxName.isEmpty ? 'Choose .pfx / .p12' : _pfxName),
            style: OutlinedButton.styleFrom(
                foregroundColor: DocInk.of(context).text,
                side: BorderSide(color: DocInk.of(context).border),
                textStyle: GoogleFonts.firaCode(fontSize: 11)),
          ),
          const SizedBox(height: 8),
          _smallField('Certificate password', _pw, obscure: true),
          _smallField('Signer name', _name),
          _smallField('Reason', _reason),
          _smallField('Location', _location),
          const DocHint(
              'A cryptographic CMS signature is embedded in the PDF.'),
        ],
      );

  Widget _smallField(String label, TextEditingController c,
          {bool obscure = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: c,
          obscureText: obscure,
          style: GoogleFonts.firaCode(fontSize: 11.5, color: DocInk.of(context).text),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: GoogleFonts.firaCode(fontSize: 10, color: DocInk.of(context).muted),
            isDense: true,
            enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: DocInk.of(context).border)),
            focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: DocInk.of(context).green)),
          ),
        ),
      );

  Widget _pageCanvas() {
    final png = _pagePng;
    if (png == null) {
      return _busy
          ? Center(
              child: CircularProgressIndicator(color: DocInk.of(context).green))
          : const DocHint('No page to display.');
    }
    return LayoutBuilder(builder: (context, cons) {
      final scale = (cons.maxWidth - 20) / _pageDim.width;
      _displayScale = scale;
      final w = _pageDim.width * scale;
      final h = _pageDim.height * scale;
      return Column(
        children: [
          GestureDetector(
            onTapUp: (d) => _place(d.localPosition),
            child: Container(
              width: w,
              height: h,
              decoration:
                  BoxDecoration(border: Border.all(color: DocInk.of(context).border)),
              child: Image.memory(png, fit: BoxFit.fill),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(LucideIcons.chevronLeft, size: 16),
                color: DocInk.of(context).text,
                onPressed:
                    _page > 0 && !_busy ? () => _loadPage(_page - 1) : null,
              ),
              DocHint('${_page + 1} / $_pageCount'),
              IconButton(
                icon: const Icon(LucideIcons.chevronRight, size: 16),
                color: DocInk.of(context).text,
                onPressed: _page + 1 < _pageCount && !_busy
                    ? () => _loadPage(_page + 1)
                    : null,
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _StrokePainter extends CustomPainter {
  final List<List<ui.Offset>> strokes;
  final List<ui.Offset>? active;
  final DocInk ink;
  const _StrokePainter(this.strokes, this.active, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = ui.Paint()
      ..color = ink.text
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    for (final s in [for (final s in strokes) s, if (active != null) active!]) {
      for (var i = 1; i < s.length; i++) {
        canvas.drawLine(s[i - 1], s[i], paint);
      }
      if (s.length == 1) canvas.drawCircle(s.first, 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokePainter old) =>
      old.strokes != strokes || old.active != active || old.ink != ink;
}
