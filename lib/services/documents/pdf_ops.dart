// ignore_for_file: depend_on_referenced_packages
import 'dart:io' show File, Platform;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'doc_models.dart';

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
    final out = await open(docs.first.bytes, password: docs.first.password);
    try {
      onProgress?.call(1, docs.length);
      for (var d = 1; d < docs.length; d++) {
        final src = await open(docs[d].bytes, password: docs[d].password);
        try {
          for (var i = 0; i < src.pages.count; i++) {
            final page = src.pages[i];
            final size = page.size;
            final rotation = page.rotation;
            PdfTemplate tpl;
            try {
              tpl = page.createTemplate();
            } catch (_) {
              // Templates cannot carry annotations: flatten only the appended
              // page. Pages from the first document keep their annotations.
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
        onProgress?.call(d + 1, docs.length);
      }
      out.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await out.save());
    } finally {
      out.dispose();
    }
  }

  /// Extracts the given 1-based pages in their original document order.
  ///
  /// Removing pages in place keeps annotations, links and form fields on the
  /// pages that remain. (The previous template-copy path flattened them.)
  static Future<Uint8List> extractPages(
    Uint8List bytes,
    List<int> pages, {
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      final keep = pages
          .map((p) => p - 1)
          .where((p) => p >= 0 && p < doc.pages.count)
          .toSet();
      if (keep.isEmpty) {
        throw const DocException('No pages selected.');
      }
      for (var i = doc.pages.count - 1; i >= 0; i--) {
        if (!keep.contains(i)) doc.pages.removeAt(i);
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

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
    bool allowPrint = true,
    bool allowCopy = true,
    bool allowModify = true,
    bool allowAnnotate = true,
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
      final permissions = doc.security.permissions;
      final granted = <PdfPermissionsFlags>[
        if (allowPrint) PdfPermissionsFlags.print,
        if (allowCopy) PdfPermissionsFlags.copyContent,
        if (allowModify) PdfPermissionsFlags.editContent,
        if (allowAnnotate) PdfPermissionsFlags.editAnnotations,
      ];
      if (granted.isEmpty) {
        permissions.add(PdfPermissionsFlags.none);
      } else {
        for (final flag in granted) {
          permissions.add(flag);
        }
      }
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

  /// Re-encodes with best compression and optionally downsamples image streams. Never grows a file.
  static Future<({Uint8List bytes, int before, int after})> compress(
    Uint8List bytes, {
    String? password,
    int quality = 75,
    double maxDpi = 150,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      doc.compressionLevel = PdfCompressionLevel.best;
      final out = Uint8List.fromList(await doc.save());

      // If standard compression reduced the size by > 5%, use it
      if (out.length < bytes.length * 0.95) {
        return (bytes: out, before: bytes.length, after: out.length);
      }

      // Advanced image stream compression: rasterize pages at target maxDpi and re-encode
      try {
        final compressedImages = await pdfToImages(
          bytes,
          jpeg: true,
          quality: quality.clamp(30, 90),
          dpi: maxDpi,
          password: password,
        );
        if (compressedImages.isNotEmpty) {
          final downsampledPdf = await imagesToPdf(
            compressedImages.map((o) => DocFile(name: o.name, bytes: o.bytes)).toList(),
            pageSize: 'auto',
          );
          if (downsampledPdf.length < bytes.length) {
            return (bytes: downsampledPdf, before: bytes.length, after: downsampledPdf.length);
          }
        }
      } catch (_) {}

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

  /// Inverse of [toPagePoint]: page points back to display pixels.
  static Offset toDisplayPoint(
      double px, double py, Size page, int rotation, double dpi) {
    final s = dpi / 72;
    return switch (rotation) {
      90 => Offset(py * s, (page.height - px) * s),
      180 => Offset((page.width - px) * s, (page.height - py) * s),
      270 => Offset((page.width - py) * s, px * s),
      _ => Offset(px * s, py * s),
    };
  }

  /// Maps a page-space rectangle to display pixels, including rotation.
  static Rect toDisplayRect(
      Rect rect, Size page, int rotation, double dpi) {
    final corners = [
      toDisplayPoint(rect.left, rect.top, page, rotation, dpi),
      toDisplayPoint(rect.right, rect.top, page, rotation, dpi),
      toDisplayPoint(rect.right, rect.bottom, page, rotation, dpi),
      toDisplayPoint(rect.left, rect.bottom, page, rotation, dpi),
    ];
    var left = corners.first.dx;
    var right = corners.first.dx;
    var top = corners.first.dy;
    var bottom = corners.first.dy;
    for (final p in corners.skip(1)) {
      if (p.dx < left) left = p.dx;
      if (p.dx > right) right = p.dx;
      if (p.dy < top) top = p.dy;
      if (p.dy > bottom) bottom = p.dy;
    }
    return Rect.fromLTRB(left, top, right, bottom);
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
            case EditKind.redact:
              throw const DocException(
                  'Redaction must be applied with PdfOps.redact().');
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

  /// Permanently redacts [boxes] by rasterizing only the affected pages and
  /// painting solid black over the selected areas. The replaced pages contain
  /// only pixels, so the covered text is no longer present in the PDF content
  /// stream. Unaffected pages keep their original text, links, annotations and
  /// form fields.
  ///
  /// [boxes] use the same display-pixel coordinates as [applyEdits] at [dpi].
  static Future<Uint8List> redactAreas(
    Uint8List bytes,
    Map<int, List<EditShape>> boxes, {
    double dpi = 144,
    String? password,
  }) async {
    final pages = boxes.entries
        .where((e) => e.value.any(
            (s) => s.kind == EditKind.redact && s.points.length >= 4))
        .map((e) => e.key)
        .toList()
      ..sort((a, b) => b.compareTo(a));
    if (pages.isEmpty) {
      throw const DocException('Draw at least one redaction box first.');
    }
    final src = password == null || password.isEmpty
        ? bytes
        : await unlock(bytes, password: password);
    final doc = await open(bytes, password: password);
    try {
      for (final pageIndex in pages) {
        if (pageIndex < 0 || pageIndex >= doc.pages.count) continue;
        final rasters =
            await Printing.raster(src, pages: [pageIndex], dpi: dpi).toList();
        if (rasters.isEmpty) {
          throw const DocException('A page could not be rasterized.');
        }
        final png = await rasters.first.toPng();
        final im = img.decodeImage(png);
        if (im == null) {
          throw const DocException('A page could not be rasterized.');
        }
        for (final s in boxes[pageIndex] ?? const <EditShape>[]) {
          if (s.kind != EditKind.redact || s.points.length < 4) continue;
          img.fillRect(im,
              x1: s.points[0].round(),
              y1: s.points[1].round(),
              x2: s.points[2].round(),
              y2: s.points[3].round(),
              color: img.ColorRgb8(0, 0, 0));
        }
        final flat = Uint8List.fromList(img.encodePng(im));
        final pageSize = Size(im.width * 72 / dpi, im.height * 72 / dpi);
        final replacement =
            doc.pages.insert(pageIndex, pageSize, _noMargins());
        replacement.graphics.drawImage(
          PdfBitmap(flat),
          Rect.fromLTWH(0, 0, pageSize.width, pageSize.height),
        );
        // The inserted page is at pageIndex; the original shifted to +1.
        doc.pages.removeAt(pageIndex + 1);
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
    String? script,
    double dpi = 150,
  }) =>
      writeOcrLayers(
        bytes,
        {page: lines},
        rotations: {page: rotation},
        password: password,
        script: script,
        dpi: dpi,
      );

  /// Bakes OCR text for many pages in a single open/save cycle.
  static Future<Uint8List> writeOcrLayers(
    Uint8List bytes,
    Map<int, List<OcrTextBox>> layers, {
    required Map<int, int> rotations,
    String? password,
    String? script,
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
          final f = await textFont(fs, script: script);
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

  static final _unicodeFonts = <String, Uint8List?>{};
  static final _fontLoading = <String, Future<Uint8List?>>{};

  /// A Unicode TrueType font for text drawn into PDFs (Helvetica only
  /// covers Latin-1). [script] selects CJK/Devanagari system fonts when
  /// available, then falls back to the default Unicode font and Helvetica.
  static Future<PdfFont> textFont(double size, {String? script}) async {
    final key = (script ?? 'default').toLowerCase();
    if (!_unicodeFonts.containsKey(key)) {
      _fontLoading[key] ??= _loadUnicodeFont(key);
      _unicodeFonts[key] = await _fontLoading[key];
    }
    final bytes = _unicodeFonts[key];
    if (bytes != null) {
      try {
        return PdfTrueTypeFont(bytes, size);
      } catch (_) {}
    }
    if (key != 'default') {
      final fallback = _unicodeFonts['default'];
      if (fallback != null) {
        try {
          return PdfTrueTypeFont(fallback, size);
        } catch (_) {}
      }
    }
    return PdfStandardFont(PdfFontFamily.helvetica, size);
  }

  /// Stamps a diagonal watermark text across all pages.
  static Future<Uint8List> watermark(
    Uint8List bytes, {
    required String text,
    double opacity = 0.25,
    double angle = -45,
    String position = 'center',
    int fontSize = 36,
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      final font = await textFont(fontSize.toDouble());
      for (var i = 0; i < doc.pages.count; i++) {
        final page = doc.pages[i];
        final g = page.graphics;
        final size = page.size;
        final state = g.save();
        g.setTransparency(opacity.clamp(0.05, 0.95));
        final pos = position.toLowerCase();
        final dy = pos == 'top'
            ? size.height * 0.22
            : pos == 'bottom'
                ? size.height * 0.78
                : size.height / 2;
        g.translateTransform(size.width / 2, dy);
        g.rotateTransform(angle);
        final fs = fontSize.toDouble();
        g.drawString(
          text,
          font,
          brush: PdfSolidBrush(PdfColor(100, 100, 100)),
          bounds: Rect.fromLTWH(-size.width / 2, -fs * 0.6, size.width, fs * 1.6),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        g.restore(state);
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Updates PDF document information metadata.
  static Future<Uint8List> updateMetadata(
    Uint8List bytes, {
    required String title,
    required String author,
    required String subject,
    required String keywords,
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      doc.documentInformation.title = title;
      doc.documentInformation.author = author;
      doc.documentInformation.subject = subject;
      doc.documentInformation.keywords = keywords;
      doc.documentInformation.creator = 'CubicDocuments Converter';
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Permanently redacts every text line containing [keyword].
  ///
  /// Matching lines are converted to redaction boxes and the affected pages
  /// are rasterized by [redactAreas], so the original text is removed from
  /// the PDF content stream rather than merely covered.
  static Future<Uint8List> redact(
    Uint8List bytes, {
    required String keyword,
    String? password,
  }) async {
    final needle = keyword.trim().toLowerCase();
    if (needle.isEmpty) {
      throw const DocException('Enter a keyword to redact.');
    }
    const dpi = 200.0;
    final boxes = <int, List<EditShape>>{};
    final doc = await open(bytes, password: password);
    try {
      final extractor = PdfTextExtractor(doc);
      for (var i = 0; i < doc.pages.count; i++) {
        final size = doc.pages[i].size;
        final rotation = _rotationOf(doc.pages[i].rotation);
        final lines =
            extractor.extractTextLines(startPageIndex: i, endPageIndex: i);
        for (final line in lines) {
          if (!line.text.toLowerCase().contains(needle)) continue;
          final r = toDisplayRect(line.bounds, size, rotation, dpi);
          (boxes[i] ??= <EditShape>[]).add(EditShape(
            kind: EditKind.redact,
            points: [r.left, r.top, r.right, r.bottom],
            color: 0xff000000,
          ));
        }
      }
    } finally {
      doc.dispose();
    }
    if (boxes.isEmpty) {
      throw DocException('No matches found for "$keyword".');
    }
    return redactAreas(bytes, boxes, dpi: dpi, password: password);
  }

  /// Replaces whole matching text lines with [replace].
  ///
  /// The affected pages are rasterized so the original line is removed from
  /// the content stream, then the replacement is drawn on the flattened page.
  /// This is a line-level editor, not a full rich-text layout editor.
  static Future<Uint8List> replaceTextLines(
    Uint8List bytes, {
    required String find,
    required String replace,
    String? password,
  }) async {
    final needle = find.trim().toLowerCase();
    if (needle.isEmpty) {
      throw const DocException('Enter the text to find.');
    }
    const dpi = 200.0;
    final matches = <int, List<({Rect display, Rect page, double size})>>{};
    final scan = await open(bytes, password: password);
    try {
      final extractor = PdfTextExtractor(scan);
      for (var i = 0; i < scan.pages.count; i++) {
        final pageSize = scan.pages[i].size;
        final rotation = _rotationOf(scan.pages[i].rotation);
        final lines =
            extractor.extractTextLines(startPageIndex: i, endPageIndex: i);
        for (final line in lines) {
          if (!line.text.toLowerCase().contains(needle)) continue;
          final display = toDisplayRect(line.bounds, pageSize, rotation, dpi);
          final pageRect = Rect.fromLTRB(
            display.left * 72 / dpi,
            display.top * 72 / dpi,
            display.right * 72 / dpi,
            display.bottom * 72 / dpi,
          );
          (matches[i] ??= []).add((
            display: display,
            page: pageRect,
            size: line.fontSize <= 0 ? 12 : line.fontSize,
          ));
        }
      }
    } finally {
      scan.dispose();
    }
    if (matches.isEmpty) {
      throw DocException('No text matched "$find".');
    }

    final src = password == null || password.isEmpty
        ? bytes
        : await unlock(bytes, password: password);
    final doc = await open(bytes, password: password);
    try {
      final pageIndexes = matches.keys.toList()
        ..sort((a, b) => b.compareTo(a));
      for (final pageIndex in pageIndexes) {
        if (pageIndex < 0 || pageIndex >= doc.pages.count) continue;
        final rasters =
            await Printing.raster(src, pages: [pageIndex], dpi: dpi).toList();
        if (rasters.isEmpty) {
          throw const DocException('A page could not be rasterized.');
        }
        final png = await rasters.first.toPng();
        final im = img.decodeImage(png);
        if (im == null) {
          throw const DocException('A page could not be rasterized.');
        }
        for (final m in matches[pageIndex]!) {
          img.fillRect(im,
              x1: m.display.left.round(),
              y1: m.display.top.round(),
              x2: m.display.right.round(),
              y2: m.display.bottom.round(),
              color: img.ColorRgb8(255, 255, 255));
        }
        final flat = Uint8List.fromList(img.encodePng(im));
        final pageSize = Size(im.width * 72 / dpi, im.height * 72 / dpi);
        final replacement =
            doc.pages.insert(pageIndex, pageSize, _noMargins());
        replacement.graphics.drawImage(
          PdfBitmap(flat),
          Rect.fromLTWH(0, 0, pageSize.width, pageSize.height),
        );
        for (final m in matches[pageIndex]!) {
          replacement.graphics.drawString(
            replace,
            await textFont(m.size),
            brush: PdfSolidBrush(_pdfColor(0xff111827)),
            bounds: m.page,
            format: PdfStringFormat(
              alignment: PdfTextAlignment.left,
              lineAlignment: PdfVerticalAlignment.top,
              wordWrap: PdfWordWrapType.none,
            ),
          );
        }
        doc.pages.removeAt(pageIndex + 1);
      }
      doc.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await doc.save());
    } finally {
      doc.dispose();
    }
  }

  /// Counts signature dictionaries in a PDF. This is a presence check only;
  /// it does not validate the cryptographic signature or certificate.
  static int signatureCount(Uint8List bytes) {
    final text = String.fromCharCodes(bytes);
    final ranges = RegExp(r'/ByteRange').allMatches(text).length;
    final contents = RegExp(r'/Contents').allMatches(text).length;
    return ranges < contents ? ranges : contents;
  }

  /// Flattens every page to an image, removing form fields and annotations.
  static Future<Uint8List> flatten(
    Uint8List bytes, {
    String? password,
    double dpi = 144,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await unlock(bytes, password: password);
    final out = PdfDocument();
    try {
      await for (final raster in Printing.raster(src, dpi: dpi)) {
        final png = await raster.toPng();
        final im = img.decodeImage(png);
        if (im == null) {
          throw const DocException('A page could not be rasterized.');
        }
        final flat = Uint8List.fromList(img.encodePng(im));
        out.pageSettings.size =
            Size(im.width * 72 / dpi, im.height * 72 / dpi);
        out.pageSettings.margins = _noMargins();
        final page = out.pages.add();
        page.graphics.drawImage(
          PdfBitmap(flat),
          Rect.fromLTWH(0, 0, page.size.width, page.size.height),
        );
      }
      out.compressionLevel = PdfCompressionLevel.normal;
      return Uint8List.fromList(await out.save());
    } finally {
      out.dispose();
    }
  }

  /// Compares two PDF files and returns a markdown text diff report.
  static Future<String> compare(
    Uint8List bytes1,
    Uint8List bytes2, {
    String? password1,
    String? password2,
  }) async {
    final text1 = await extractText(bytes1, password: password1);
    final text2 = await extractText(bytes2, password: password2);
    final report = StringBuffer('# PDF Comparison Report\n\n');

    if (text1 == text2) {
      report.writeln('**Text**: Identical in both documents.\n');
    } else {
      report.writeln('**Text**: Different.');
      report.writeln('- Document 1: ${text1.length} chars');
      report.writeln('- Document 2: ${text2.length} chars\n');
    }

    report.writeln('## Visual page comparison (72 dpi)\n');
    final aPages = await rasterPages(bytes1, dpi: 72, password: password1);
    final bPages = await rasterPages(bytes2, dpi: 72, password: password2);
    final count =
        aPages.length > bPages.length ? aPages.length : bPages.length;
    for (var i = 0; i < count; i++) {
      if (i >= aPages.length || i >= bPages.length) {
        report.writeln(
            '- Page ${i + 1}: only present in document ${i < aPages.length ? 1 : 2}.');
        continue;
      }
      final a = img.decodeImage(aPages[i]);
      final b = img.decodeImage(bPages[i]);
      if (a == null || b == null || a.width != b.width || a.height != b.height) {
        report.writeln('- Page ${i + 1}: different page dimensions.');
        continue;
      }
      var changed = 0;
      var sampled = 0;
      for (var y = 0; y < a.height; y += 2) {
        for (var x = 0; x < a.width; x += 2) {
          sampled++;
          final pa = a.getPixel(x, y);
          final pb = b.getPixel(x, y);
          if (pa.r != pb.r || pa.g != pb.g || pa.b != pb.b) changed++;
        }
      }
      final pct = sampled == 0 ? 0.0 : changed * 100 / sampled;
      report.writeln(
          '- Page ${i + 1}: ${pct.toStringAsFixed(1)}% of sampled pixels differ.');
    }
    return report.toString();
  }

  /// Exports PDF page text/content as SVG vector graphics.
  static Future<List<DocOutput>> pdfToSvg(
    Uint8List bytes, {
    String? password,
  }) async {
    final doc = await open(bytes, password: password);
    try {
      final out = <DocOutput>[];
      for (var i = 0; i < doc.pages.count; i++) {
        final page = doc.pages[i];
        final size = page.size;
        final text = PdfTextExtractor(doc).extractText(startPageIndex: i, endPageIndex: i);
        final svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="${size.width}" height="${size.height}" viewBox="0 0 ${size.width} ${size.height}">
  <rect width="100%" height="100%" fill="#ffffff"/>
  <text x="40" y="60" font-family="monospace" font-size="14" fill="#111827">
    <tspan x="40" dy="0">${text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')}</tspan>
  </text>
</svg>''';
        out.add(DocOutput(
          name: 'page-${i + 1}.svg',
          bytes: Uint8List.fromList(svg.codeUnits),
          mime: 'image/svg+xml',
        ));
      }
      return out;
    } finally {
      doc.dispose();
    }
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
}
