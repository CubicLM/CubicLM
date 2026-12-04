// ignore_for_file: depend_on_referenced_packages
import 'dart:io' show File, Platform;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'doc_models.dart';

/// One drawn object in the visual editor (display pixels at [dpi]).
enum EditKind { text, rect, ellipse, line, pen, highlight, image }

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

  /// Opens a PDF, translating Syncfusion's exceptions into readable ones.
  static Future<PdfDocument> open(Uint8List bytes, {String? password}) async {
    PdfDocument doc;
    try {
      doc = PdfDocument(inputBytes: bytes, password: password);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('password') ||
          msg.contains('encrypt') ||
          msg.contains('decrypt') ||
          msg.contains('bad user')) {
        throw DocException(password == null || password.isEmpty
            ? 'This PDF is password-protected.'
            : 'Wrong password for this PDF.');
      }
      throw const DocException('Could not open this PDF. It may be damaged.');
    }
    if (doc.pages.count == 0) {
      doc.dispose();
      throw const DocException('This PDF has no pages.');
    }
    return doc;
  }

  /// Page count + whether a password is needed.
  ///
  /// When [password] is supplied, the count is read from the decrypted
  /// document; nothing is cached for password-protected files.
  static Future<(int, bool)> probe(Uint8List bytes, {String? password}) async {
    if (password != null && password.isNotEmpty) {
      try {
        final d = await open(bytes, password: password);
        final r = (d.pages.count, false);
        d.dispose();
        return r;
      } on DocException {
        return (0, true);
      }
    }
    final key = '${bytes.length}:${_hash(bytes)}';
    final hit = _probeCache[key];
    if (hit != null) return hit;
    try {
      final d = await open(bytes);
      final r = (d.pages.count, false);
      d.dispose();
      _probeCache[key] = r;
      return r;
    } on DocException {
      return (0, true);
    }
  }

  /// Stored rotation (0/90/180/270) of every page.
  static Future<List<int>> pageRotations(Uint8List bytes,
      {String? password}) async {
    final d = await open(bytes, password: password);
    try {
      return [
        for (var i = 0; i < d.pages.count; i++) _rotationOf(d.pages[i].rotation)
      ];
    } finally {
      d.dispose();
    }
  }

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

  static Future<Uint8List> merge(
    List<({Uint8List bytes, String? password})> docs, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (docs.isEmpty) throw const DocException('Add at least one PDF.');
    final sources = <({Uint8List bytes, String? password, List<int> pages})>[];
    for (var i = 0; i < docs.length; i++) {
      final d = docs[i];
      var n = (await probe(d.bytes)).$1;
      if (n == 0 && (d.password?.isNotEmpty ?? false)) {
        final opened = await open(d.bytes, password: d.password);
        n = opened.pages.count;
        opened.dispose();
      }
      if (n == 0) throw DocException('Document ${i + 1} needs a password.');
      sources.add((
        bytes: d.bytes,
        password: d.password,
        pages: List.generate(n, (x) => x),
      ));
      onProgress?.call(i + 1, docs.length);
    }
    return _copy(sources);
  }

  /// Extracts the given 1-based pages (in the given order).
  static Future<Uint8List> extractPages(
    Uint8List bytes,
    List<int> pages, {
    String? password,
  }) =>
      _copy([
        (
          bytes: bytes,
          password: password,
          pages: pages.map((p) => p - 1).toList(),
        ),
      ]);

  static Future<Uint8List> deletePages(
    Uint8List bytes,
    Set<int> remove, {
    String? password,
  }) async {
    final n = await _pageCount(bytes, password);
    final keep = <int>[];
    for (var p = 1; p <= n; p++) {
      if (!remove.contains(p)) keep.add(p);
    }
    if (keep.isEmpty) {
      throw const DocException('You cannot delete every page.');
    }
    return extractPages(bytes, keep, password: password);
  }

  static Future<int> _pageCount(Uint8List bytes, String? password) async {
    if (password == null || password.isEmpty) return (await probe(bytes)).$1;
    final d = await open(bytes, password: password);
    final n = d.pages.count;
    d.dispose();
    return n;
  }

  /// Rotates [pages] (0-based; null = all) by [degrees] clockwise.
  static Future<Uint8List> rotate(
    Uint8List bytes, {
    required int degrees,
    Set<int>? pages,
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      const angles = [
        PdfPageRotateAngle.rotateAngle0,
        PdfPageRotateAngle.rotateAngle90,
        PdfPageRotateAngle.rotateAngle180,
        PdfPageRotateAngle.rotateAngle270,
      ];
      final add = ((degrees % 360) ~/ 90) % 4;
      for (var i = 0; i < doc.pages.count; i++) {
        if (pages != null && !pages.contains(i)) continue;
        final cur = angles.indexOf(doc.pages[i].rotation);
        doc.pages[i].rotation = angles[(cur + add) % 4];
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  // ── security ─────────────────────────────────────────────────────

  static Future<Uint8List> protect(
    Uint8List bytes, {
    required String userPassword,
    String? ownerPassword,
    String? password,
  }) async {
    if (userPassword.length < 4) {
      throw const DocException('Use a password of at least 4 characters.');
    }
    final doc = await open(bytes, password: password);
    try {
      doc.security.algorithm = PdfEncryptionAlgorithm.aesx256Bit;
      doc.security.userPassword = userPassword;
      doc.security.ownerPassword =
          ownerPassword?.isNotEmpty == true ? ownerPassword! : userPassword;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Rebuilds the document without its encryption.
  static Future<Uint8List> unlock(Uint8List bytes,
      {required String password}) async {
    final n = await _pageCount(bytes, password);
    return _copy([
      (bytes: bytes, password: password, pages: List.generate(n, (x) => x)),
    ]);
  }

  // ── compress ────────────────────────────────────────────────────

  /// Re-encodes with the best compression. Never grows a file.
  static Future<({Uint8List bytes, int before, int after})> compress(
    Uint8List bytes, {
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      doc.compressionLevel = PdfCompressionLevel.best;
      final out = Uint8List.fromList(await doc.save());
      final best = out.length < bytes.length ? out : bytes;
      return (bytes: best, before: bytes.length, after: best.length);
    } finally {
      doc.dispose();
    }
  }

  // ── raster ──────────────────────────────────────────────────────

  /// Renders pages to PNG at [dpi]. [pages] are 0-based; null = all.
  static Future<List<Uint8List>> rasterPages(
    Uint8List bytes, {
    double dpi = 72,
    List<int>? pages,
    String? password,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await unlock(bytes, password: password);
    final out = <Uint8List>[];
    await for (final r in Printing.raster(src, pages: pages, dpi: dpi)) {
      out.add(await r.toPng());
    }
    if (out.isEmpty) throw const DocException('Could not render this PDF.');
    return out;
  }

  /// PDF → one image per page.
  static Future<List<DocOutput>> pdfToImages(
    Uint8List bytes, {
    required bool jpeg,
    int quality = 90,
    double dpi = 150,
    String? password,
    String? nameStem,
    void Function(int done, int total)? onProgress,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await unlock(bytes, password: password);
    final total = (await probe(src)).$1;
    final stem = nameStem == null || nameStem.isEmpty ? 'document' : nameStem;
    final out = <DocOutput>[];
    var idx = 0;
    await for (final r in Printing.raster(src, dpi: dpi)) {
      final im = img.Image.fromBytes(
        width: r.width,
        height: r.height,
        bytes: r.pixels.buffer,
        order: img.ChannelOrder.rgba,
      );
      final data = jpeg
          ? Uint8List.fromList(img.encodeJpg(im, quality: quality))
          : await r.toPng();
      idx++;
      out.add(DocOutput(
        name: '$stem-page-$idx.${jpeg ? 'jpg' : 'png'}',
        bytes: data,
        mime: jpeg ? 'image/jpeg' : 'image/png',
      ));
      onProgress?.call(idx, total < idx ? idx : total);
    }
    if (out.isEmpty) throw const DocException('Could not render this PDF.');
    return out;
  }

  static Size _pageSize(String id, img.Image first, bool landscape) {
    final Size base = switch (id) {
      'a4' => const Size(595.28, 841.89),
      'letter' => const Size(612, 792),
      'a5' => const Size(419.53, 595.28),
      _ => Size(first.width.toDouble(), first.height.toDouble()),
    };
    final portrait = base.width <= base.height;
    if (landscape && portrait) return Size(base.height, base.width);
    return base;
  }

  /// JPG / PNG / BMP / TIFF / GIF / WebP → one PDF.
  static Future<Uint8List> imagesToPdf(
    List<DocFile> images, {
    String pageSize = 'auto',
    bool landscape = false,
    bool fit = true,
    double margin = 0,
    void Function(int done, int total)? onProgress,
  }) async {
    if (images.isEmpty) throw const DocException('Add at least one image.');
    final doc = PdfDocument();
    try {
      doc.compressionLevel = PdfCompressionLevel.normal;
      img.Image? first;
      final decoded = <img.Image?>[];
      for (final f in images) {
        img.Image? im;
        try {
          im = img.decodeImage(f.bytes);
          if (im != null) im = img.bakeOrientation(im);
        } catch (_) {}
        decoded.add(im);
        if (im != null) first ??= im;
        onProgress?.call(decoded.length, images.length);
      }
      if (first == null) {
        throw const DocException('None of these images could be read.');
      }
      final ps = _pageSize(pageSize, first, landscape);
      for (var i = 0; i < decoded.length; i++) {
        final im = decoded[i];
        final src = images[i].bytes;
        final isJpg = images[i].ext == 'jpg' || images[i].ext == 'jpeg';
        PdfBitmap bmp;
        if (im == null) {
          // Not decodable by us — hand the bytes to the PDF engine as-is.
          bmp = PdfBitmap(src);
        } else {
          var use = im;
          final longSide = im.width > im.height ? im.width : im.height;
          if (longSide > 2400) {
            final k = 2400 / longSide;
            use = img.copyResize(im,
                width: (im.width * k).round(), height: (im.height * k).round());
          }
          final resized = !identical(use, im);
          bmp = (!resized && isJpg)
              ? PdfBitmap(src)
              : PdfBitmap(_encodeForPdf(use, isJpg));
        }
        var pageDim = ps;
        if (pageSize == 'auto') {
          pageDim = Size(
            (im?.width ?? 1000).toDouble(),
            (im?.height ?? 1000).toDouble(),
          );
        }
        doc.pageSettings.size = pageDim;
        doc.pageSettings.margins = _noMargins();
        final page = doc.pages.add();
        if (pageSize == 'auto') {
          page.graphics.drawImage(bmp, Offset.zero & pageDim);
        } else {
          final iw = (im?.width ?? pageDim.width).toDouble();
          final ih = (im?.height ?? pageDim.height).toDouble();
          final availW = pageDim.width - margin * 2;
          final availH = pageDim.height - margin * 2;
          final k = fit
              ? (availW / iw < availH / ih ? availW / iw : availH / ih)
              : (availW / iw > availH / ih ? availW / iw : availH / ih);
          final dw = iw * k;
          final dh = ih * k;
          page.graphics.drawImage(
            bmp,
            Rect.fromLTWH(
              margin + (availW - dw) / 2,
              margin + (availH - dh) / 2,
              dw,
              dh,
            ),
          );
        }
      }
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  static Uint8List _encodeForPdf(img.Image im, bool preferJpg) {
    if (preferJpg && !im.hasAlpha) {
      return Uint8List.fromList(img.encodeJpg(im, quality: 92));
    }
    return Uint8List.fromList(img.encodePng(im));
  }

  // ── visual edits (editor, signature) ────────────────────────────

  /// Maps display pixels (a render at [dpi] of the page as shown) to PDF
  /// points in the page's stored (unrotated) space.
  static Offset toPagePoint(
      double dx, double dy, Size page, int rotation, double dpi) {
    final x = dx * 72 / dpi;
    final y = dy * 72 / dpi;
    switch (rotation) {
      case 90:
        return Offset(y, page.height - x); // shown rotated clockwise
      case 180:
        return Offset(page.width - x, page.height - y);
      case 270:
        return Offset(page.width - y, x);
      default:
        return Offset(x, y);
    }
  }

  static int _rotationOf(PdfPageRotateAngle a) => switch (a) {
        PdfPageRotateAngle.rotateAngle90 => 90,
        PdfPageRotateAngle.rotateAngle180 => 180,
        PdfPageRotateAngle.rotateAngle270 => 270,
        _ => 0,
      };

  static PdfColor _pdfColor(int c) =>
      PdfColor((c >> 16) & 0xff, (c >> 8) & 0xff, c & 0xff);

  /// Bakes [shapesByPage] (0-based page → shapes in display px of [dpi]).
  static Future<Uint8List> applyEdits(
    Uint8List bytes,
    Map<int, List<EditShape>> shapesByPage, {
    double dpi = 144,
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      for (final e in shapesByPage.entries) {
        if (e.key < 0 || e.key >= doc.pages.count) continue;
        final page = doc.pages[e.key];
        final g = page.graphics;
        final size = page.size;
        final rot = _rotationOf(page.rotation);
        for (final s in e.value) {
          Offset pt(int i) =>
              toPagePoint(s.points[i], s.points[i + 1], size, rot, dpi);
          final color = _pdfColor(s.color);
          final widthPt = (s.strokeWidth * 72 / dpi).clamp(0.5, 40.0);
          switch (s.kind) {
            case EditKind.text:
              final lines = s.text.split('\n');
              final fs = s.fontSize * 72 / dpi;
              final f = await textFont(fs);
              final anchor = pt(0);
              var yy = anchor.dy;
              for (final line in lines) {
                g.drawString(line, f,
                    brush: PdfSolidBrush(color),
                    bounds: Rect.fromLTWH(
                        anchor.dx, yy, size.width - anchor.dx, fs * 1.35),
                    format: PdfStringFormat());
                yy += fs * 1.35;
              }
            case EditKind.image:
              final png = s.image;
              if (png != null) {
                g.drawImage(PdfBitmap(png), Rect.fromPoints(pt(0), pt(2)));
              }
            case EditKind.rect:
            case EditKind.ellipse:
              final r = Rect.fromPoints(pt(0), pt(2));
              final pen = PdfPen(color, width: widthPt);
              if (s.kind == EditKind.rect) {
                g.drawRectangle(pen: pen, bounds: r);
              } else {
                g.drawEllipse(r, pen: pen);
              }
            case EditKind.line:
            case EditKind.pen:
            case EditKind.highlight:
              final path = PdfPath();
              for (var i = 0; i + 3 < s.points.length; i += 2) {
                path.addLine(pt(i), pt(i + 2));
              }
              if (s.kind == EditKind.highlight) {
                final state = g.save();
                g.setTransparency(0.35);
                g.drawPath(path,
                    pen: PdfPen(color,
                        width: (s.strokeWidth * 72 / dpi).clamp(4, 60),
                        lineCap: PdfLineCap.round,
                        lineJoin: PdfLineJoin.round));
                g.restore(state);
              } else {
                g.drawPath(path,
                    pen: PdfPen(color,
                        width: widthPt,
                        lineCap: PdfLineCap.round,
                        lineJoin: PdfLineJoin.round));
              }
          }
        }
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Draws a signature PNG with its top-left at display (dx, dy), [widthPx]
  /// wide. Works on rotated pages too (the bitmap is pre-rotated).
  static Future<Uint8List> placeSignature(
    Uint8List bytes, {
    required int page,
    required Uint8List png,
    required double dx,
    required double dy,
    required double widthPx,
    String? password,
    double dpi = 144,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      final p = doc.pages[page];
      var im = img.decodeImage(png);
      if (im == null) throw const DocException('Signature image is invalid.');
      final rot = _rotationOf(p.rotation);
      if (rot == 90) {
        im = img.copyRotate(im, angle: 270);
      } else if (rot == 180) {
        im = img.copyRotate(im, angle: 180);
      } else if (rot == 270) {
        im = img.copyRotate(im, angle: 90);
      }
      final stamp = Uint8List.fromList(img.encodePng(im));
      final hPx = widthPx * im.height / im.width;
      final a = toPagePoint(dx, dy, p.size, rot, dpi);
      final b = toPagePoint(dx + widthPx, dy + hPx, p.size, rot, dpi);
      p.graphics.drawImage(
        PdfBitmap(stamp),
        Rect.fromLTWH(
          a.dx < b.dx ? a.dx : b.dx,
          a.dy < b.dy ? a.dy : b.dy,
          (a.dx - b.dx).abs(),
          (a.dy - b.dy).abs(),
        ),
      );
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Cryptographic signature with a .pfx / .p12 digital ID.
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
  }) async {
    final doc = await open(bytes, password: password);
    try {
      final p = doc.pages[page];
      final cert = PdfCertificate(pfx, pfxPassword);
      final rot = _rotationOf(p.rotation);
      final a = toPagePoint(dx, dy, p.size, rot, dpi);
      final b = toPagePoint(dx + 180, dy + 50, p.size, rot, dpi);
      final rect = Rect.fromLTWH(
        a.dx < b.dx ? a.dx : b.dx,
        a.dy < b.dy ? a.dy : b.dy,
        (a.dx - b.dx).abs(),
        (a.dy - b.dy).abs(),
      );
      final sig = PdfSignature(
        signedName: name,
        locationInfo: location,
        reason: reason,
        contactInfo: 'Signed with CubicDocuments',
        certificate: cert,
      );
      final field = PdfSignatureField(p, 'CubicLMSignature',
          signature: sig, bounds: rect);
      doc.form.fields.add(field);
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  // ── OCR ──────────────────────────────────────────────────────────

  /// Writes invisible text at [lines] (px of a [dpi] render) so the page
  /// becomes searchable and selectable. The caller OCRs the page in its
  /// *stored* orientation; [rotation] maps the boxes back onto the page.
  static Future<Uint8List> writeOcrLayer(
    Uint8List bytes,
    int page,
    List<OcrTextBox> lines, {
    required int rotation,
    String? password,
    double dpi = 150,
  }) =>
      writeOcrLayers(
        bytes,
        {page: lines},
        rotations: {page: rotation},
        password: password,
        dpi: dpi,
      );

  /// Bakes OCR text for many pages in a single open/save cycle.
  static Future<Uint8List> writeOcrLayers(
    Uint8List bytes,
    Map<int, List<OcrTextBox>> layers, {
    required Map<int, int> rotations,
    String? password,
    double dpi = 150,
  }) async {
    if (layers.isEmpty) return bytes;
    final doc = await open(bytes, password: password);
    try {
      for (final entry in layers.entries) {
        final page = entry.key;
        if (page < 0 || page >= doc.pages.count || entry.value.isEmpty) {
          continue;
        }
        final pg = doc.pages[page];
        final g = pg.graphics;
        final size = pg.size;
        final rotation = rotations[page] ?? 0;
        final state = g.save();
        g.setTransparency(0);
        for (final l in entry.value) {
          final fs = (l.h * 72 / dpi * 0.92).clamp(3.0, 80.0);
          final f = await textFont(fs);
          final a = toPagePoint(l.x, l.y, size, rotation, dpi);
          final c = toPagePoint(l.x + l.w, l.y + l.h, size, rotation, dpi);
          g.drawString(
            l.text,
            f,
            brush: PdfSolidBrush(_pdfColor(0xff000000)),
            bounds: Rect.fromLTWH(
              a.dx < c.dx ? a.dx : c.dx,
              a.dy < c.dy ? a.dy : c.dy,
              (a.dx - c.dx).abs().clamp(1.0, double.infinity),
              (a.dy - c.dy).abs().clamp(1.0, double.infinity),
            ),
            format: PdfStringFormat(
              alignment: PdfTextAlignment.left,
              lineAlignment: PdfVerticalAlignment.top,
              wordWrap: PdfWordWrapType.none,
            ),
          );
        }
        g.restore(state);
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Everything the PDF can give as plain text ("" for scanned pages).
  static Future<String> extractText(Uint8List bytes, {String? password}) async {
    final doc = await open(bytes, password: password);
    try {
      final sb = StringBuffer();
      for (var i = 0; i < doc.pages.count; i++) {
        final t = PdfTextExtractor(doc)
            .extractText(startPageIndex: i, endPageIndex: i)
            .trim();
        if (t.isNotEmpty) {
          if (sb.isNotEmpty) sb.write('\n\n');
          sb.write(t);
        }
      }
      return sb.toString();
    } finally {
      doc.dispose();
    }
  }

  // ── fonts ───────────────────────────────────────────────────────

  static Uint8List? _unicodeFont;
  static Future<Uint8List?>? _fontLoading;

  /// A Unicode TrueType font for text drawn into PDFs (Helvetica only
  /// covers Latin-1). Falls back to Helvetica when nothing is found.
  static Future<PdfFont> textFont(double size) async {
    if (_unicodeFont == null) {
      _fontLoading ??= _loadUnicodeFont();
      await _fontLoading;
    }
    if (_unicodeFont != null) {
      try {
        return PdfTrueTypeFont(_unicodeFont!, size);
      } catch (_) {}
    }
    return PdfStandardFont(PdfFontFamily.helvetica, size);
  }

  static Future<Uint8List?> _loadUnicodeFont() async {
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
}
