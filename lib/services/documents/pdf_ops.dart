// ignore_for_file: depend_on_referenced_packages
import 'dart:io' show File, Platform;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'doc_models.dart';

part 'pdf_coords.dart';
part 'pdf_core.dart';
part 'pdf_edit.dart';
part 'pdf_raster.dart';
part 'pdf_text.dart';
part 'pdf_tools.dart';

/// One drawn object in the visual editor (display pixels at [dpi]).
enum EditKind { text, rect, ellipse, line, pen, highlight, image, redact }

class EditShape {
  final EditKind kind;
  final String text;
  final List<double> points; // flat x0,y0,x1,y1,...
  final int color; // 0xAARRGGBB
  final double strokeWidth;
  final double fontSize;
  final Uint8List? image;
  const EditShape({
    required this.kind,
    this.text = '',
    required this.points,
    required this.color,
    this.strokeWidth = 3,
    this.fontSize = 18,
    this.image,
  });
}

/// One invisible text box produced by OCR, in pixels of a [dpi] render.
typedef OcrTextBox = ({String text, double x, double y, double w, double h});

/// Pure-PDF operations. Everything runs on-device.
class PdfOps {
  PdfOps._();

  static final _probeCache = <String, (int, bool)>{};


  static int _hash(Uint8List b) {
    var h = 5381;
    for (var i = 0; i < b.length; i += 997) {
      h = ((h << 5) + h + b[i]) & 0x7fffffff;
    }
    return h;
  }

  // ── organize ────────────────────────────────────────────────────

  /// Copies the listed pages (0-based, per source) into a fresh document.
  static Future<Uint8List> _copy(
    List<({Uint8List bytes, String? password, List<int> pages})> sources,
  ) async {
    final out = PdfDocument();
    try {
      for (final s in sources) {
        final src = await open(s.bytes, password: s.password);
        try {
          for (final i in s.pages) {
            if (i < 0 || i >= src.pages.count) continue;
            final page = src.pages[i];
            final size = page.size;
            final rotation = page.rotation;
            PdfTemplate tpl;
            try {
              tpl = page.createTemplate();
            } catch (_) {
              // Templates cannot carry annotations: flatten them away.
              _stripAnnotations(page);
              tpl = page.createTemplate();
            }
            out.pageSettings.size = size;
            out.pageSettings.margins = _noMargins();
            final np = out.pages.add();
            np.rotation = rotation;
            np.graphics.drawPdfTemplate(tpl, Offset.zero, tpl.size);
          }
        } finally {
          src.dispose();
        }
      }
      out.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await out.save());
    } finally {
      out.dispose();
    }
  }

  static PdfMargins _noMargins() => PdfMargins()
    ..left = 0
    ..top = 0
    ..right = 0
    ..bottom = 0;

  static void _stripAnnotations(PdfPage page) {
    try {
      var guard = 0;
      while (page.annotations.count > 0 && guard++ < 5000) {
        page.annotations.remove(page.annotations[0]);
      }
    } catch (_) {}
  }



  static Future<int> _pageCount(Uint8List bytes, String? password) async {
    if (password == null || password.isEmpty) return (await probe(bytes)).$1;
    final d = await open(bytes, password: password);
    final n = d.pages.count;
    d.dispose();
    return n;
  }







  static Future<Uint8List?> _loadUnicodeFont(String script) async {
    if (script == 'chinese' || script == 'japanese' || script == 'korean') {
      final cjk = await _firstFont(Platform.isAndroid
          ? [
              '/system/fonts/NotoSansCJK-Regular.ttc',
              '/system/fonts/NotoSansSC-Regular.otf',
              '/system/fonts/DroidSansFallback.ttf',
            ]
          : Platform.isWindows
              ? [
                  'C:/Windows/Fonts/msyh.ttc',
                  'C:/Windows/Fonts/msyh.ttf',
                  'C:/Windows/Fonts/simsun.ttc',
                  'C:/Windows/Fonts/YuGothM.ttc',
                ]
              : Platform.isMacOS
                  ? [
                      '/System/Library/Fonts/PingFang.ttc',
                      '/System/Library/Fonts/Hiragino Sans GB.ttc',
                    ]
                  : [
                      '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
                      '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc',
                    ]);
      if (cjk != null) return cjk;
    }
    if (script == 'devanagari' || script == 'devanagiri') {
      final devanagari = await _firstFont(Platform.isAndroid
          ? ['/system/fonts/NotoSansDevanagari-Regular.ttf']
          : Platform.isWindows
              ? ['C:/Windows/Fonts/Nirmala.ttf']
              : [
                  '/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf',
                ]);
      if (devanagari != null) return devanagari;
    }
    if (Platform.isAndroid) {
      return _firstFont([
        '/system/fonts/NotoSans-Regular.ttf',
        '/system/fonts/Roboto-Regular.ttf',
      ]);
    }
    if (Platform.isWindows) {
      return _firstFont([
        'C:/Windows/Fonts/segoeui.ttf',
        'C:/Windows/Fonts/arial.ttf',
      ]);
    }
    if (Platform.isMacOS) {
      return _firstFont(['/System/Library/Fonts/Supplemental/Arial.ttf']);
    }
    if (Platform.isLinux) {
      return _firstFont([
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
        '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
      ]);
    }
    return null;
  }

  static Future<Uint8List?> _firstFont(List<String> paths) async {
    for (final path in paths) {
      try {
        final f = File(path);
        if (await f.exists() && f.lengthSync() > 10000) {
          final b = await f.readAsBytes();
          PdfTrueTypeFont(b, 12); // validates the file
          return b;
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<Uint8List> extractPages(
    Uint8List bytes,
    List<int> pages, {
    String? password,
  }) async
    => _extractPagesImpl(bytes, pages, password: password);

  static Offset toPagePoint(
      double dx, double dy, Size page, int rotation, double dpi)
    => _toPagePointImpl(dx, dy, page, rotation, dpi);

  static Future<List<DocOutput>> pdfToSvg(
    Uint8List bytes, {
    String? password,
  }) async
    => _pdfToSvgImpl(bytes, password: password);

  static Future<Uint8List> writeOcrLayers(
    Uint8List bytes,
    Map<int, List<OcrTextBox>> layers, {
    required Map<int, int> rotations,
    String? password,
    String? script,
    double dpi = 150,
  }) async
    => _writeOcrLayersImpl(bytes, layers, rotations: rotations, password: password, script: script, dpi: dpi);

  static Future<Uint8List> unlock(Uint8List bytes,
      {required String password}) async
    => _unlockImpl(bytes, password: password);

  static Future<Uint8List> redactAreas(
    Uint8List bytes,
    Map<int, List<EditShape>> boxes, {
    double dpi = 144,
    String? password,
  }) async
    => _redactAreasImpl(bytes, boxes, dpi: dpi, password: password);

  static Future<Uint8List> redact(
    Uint8List bytes, {
    required String keyword,
    String? password,
  }) async
    => _redactImpl(bytes, keyword: keyword, password: password);

  static Future<Uint8List> flatten(
    Uint8List bytes, {
    String? password,
    double dpi = 144,
  }) async
    => _flattenImpl(bytes, password: password, dpi: dpi);

  static Future<Uint8List> imagesToPdf(
    List<DocFile> images, {
    String pageSize = 'auto',
    bool landscape = false,
    bool fit = true,
    double margin = 0,
    void Function(int done, int total)? onProgress,
  }) async
    => _imagesToPdfImpl(images, pageSize: pageSize, landscape: landscape, fit: fit, margin: margin, onProgress: onProgress);

  static Future<({Uint8List bytes, int before, int after})> compress(
    Uint8List bytes, {
    String? password,
    int quality = 75,
    double maxDpi = 150,
  }) async
    => _compressImpl(bytes, password: password, quality: quality, maxDpi: maxDpi);

  static Future<Uint8List> rotate(
    Uint8List bytes, {
    required int degrees,
    Set<int>? pages,
    String? password,
  }) async
    => _rotateImpl(bytes, degrees: degrees, pages: pages, password: password);

  static Future<List<Uint8List>> rasterPages(
    Uint8List bytes, {
    double dpi = 72,
    List<int>? pages,
    String? password,
  }) async
    => _rasterPagesImpl(bytes, dpi: dpi, pages: pages, password: password);

  static Future<List<int>> pageRotations(Uint8List bytes,
      {String? password}) async
    => _pageRotationsImpl(bytes, password: password);

  static Rect toDisplayRect(
      Rect rect, Size page, int rotation, double dpi)
    => _toDisplayRectImpl(rect, page, rotation, dpi);

  static int signatureCount(Uint8List bytes)
    => _signatureCountImpl(bytes);

  static Future<String> extractText(Uint8List bytes, {String? password}) async
    => _extractTextImpl(bytes, password: password);

  static Future<PdfDocument> open(Uint8List bytes, {String? password}) async
    => _openImpl(bytes, password: password);

  static Future<Uint8List> protect(
    Uint8List bytes, {
    required String userPassword,
    String? ownerPassword,
    String? password,
    bool allowPrint = true,
    bool allowCopy = true,
    bool allowModify = true,
    bool allowAnnotate = true,
  }) async
    => _protectImpl(bytes, userPassword: userPassword, ownerPassword: ownerPassword, password: password, allowPrint: allowPrint, allowCopy: allowCopy, allowModify: allowModify, allowAnnotate: allowAnnotate);

  static Future<Uint8List> replaceTextLines(
    Uint8List bytes, {
    required String find,
    required String replace,
    String? password,
  }) async
    => _replaceTextLinesImpl(bytes, find: find, replace: replace, password: password);

  static Offset toDisplayPoint(
      double px, double py, Size page, int rotation, double dpi)
    => _toDisplayPointImpl(px, py, page, rotation, dpi);

  static Future<Uint8List> signDigitally(
    Uint8List bytes, {
    required int page,
    required Uint8List pfx,
    required String pfxPassword,
    required String name,
    required String reason,
    required String location,
    required double dx,
    required double dy,
    String? password,
    double dpi = 144,
  }) async
    => _signDigitallyImpl(bytes, page: page, pfx: pfx, pfxPassword: pfxPassword, name: name, reason: reason, location: location, dx: dx, dy: dy, password: password, dpi: dpi);

  static Future<(int, bool)> probe(Uint8List bytes, {String? password}) async
    => _probeImpl(bytes, password: password);

  static Future<Uint8List> placeSignature(
    Uint8List bytes, {
    required int page,
    required Uint8List png,
    required double dx,
    required double dy,
    required double widthPx,
    String? password,
    double dpi = 144,
  }) async
    => _placeSignatureImpl(bytes, page: page, png: png, dx: dx, dy: dy, widthPx: widthPx, password: password, dpi: dpi);

  static Future<Uint8List> applyEdits(
    Uint8List bytes,
    Map<int, List<EditShape>> shapesByPage, {
    double dpi = 144,
    String? password,
  }) async
    => _applyEditsImpl(bytes, shapesByPage, dpi: dpi, password: password);

  static Future<PdfFont> textFont(double size, {String? script}) async
    => _textFontImpl(size, script: script);

  static Future<Uint8List> watermark(
    Uint8List bytes, {
    required String text,
    double opacity = 0.25,
    double angle = -45,
    String position = 'center',
    int fontSize = 36,
    String? password,
  }) async
    => _watermarkImpl(bytes, text: text, opacity: opacity, angle: angle, position: position, fontSize: fontSize, password: password);

  static Future<String> compare(
    Uint8List bytes1,
    Uint8List bytes2, {
    String? password1,
    String? password2,
  }) async
    => _compareImpl(bytes1, bytes2, password1: password1, password2: password2);

  static Future<Uint8List> writeOcrLayer(
    Uint8List bytes,
    int page,
    List<OcrTextBox> lines, {
    required int rotation,
    String? password,
    String? script,
    double dpi = 150,
  }) =>
      _writeOcrLayerImpl(bytes, page, lines,
          rotation: rotation, password: password, script: script, dpi: dpi);

  static Future<Uint8List> updateMetadata(
    Uint8List bytes, {
    required String title,
    required String author,
    required String subject,
    required String keywords,
    String? password,
  }) async
    => _updateMetadataImpl(bytes, title: title, author: author, subject: subject, keywords: keywords, password: password);

  static Future<Uint8List> merge(
    List<({Uint8List bytes, String? password})> docs, {
    void Function(int done, int total)? onProgress,
  }) async
    => _mergeImpl(docs, onProgress: onProgress);

  static Future<Uint8List> deletePages(
    Uint8List bytes,
    Set<int> remove, {
    String? password,
  }) async
    => _deletePagesImpl(bytes, remove, password: password);

  static Future<List<DocOutput>> pdfToImages(
    Uint8List bytes, {
    required bool jpeg,
    int quality = 90,
    double dpi = 150,
    String? password,
    String? nameStem,
    void Function(int done, int total)? onProgress,
  }) async
    => _pdfToImagesImpl(bytes, jpeg: jpeg, quality: quality, dpi: dpi, password: password, nameStem: nameStem, onProgress: onProgress);
}
