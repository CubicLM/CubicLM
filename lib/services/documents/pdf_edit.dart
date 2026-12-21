part of 'pdf_ops.dart';

  PdfColor _pdfColor(int c) =>
      PdfColor((c >> 16) & 0xff, (c >> 8) & 0xff, c & 0xff);

  /// Bakes [shapesByPage] (0-based page → shapes in display px of [dpi]).

  /// Bakes [shapesByPage] (0-based page → shapes in display px of [dpi]).
  Future<Uint8List> _applyEditsImpl(
    Uint8List bytes,
    Map<int, List<EditShape>> shapesByPage, {
    double dpi = 144,
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
    try {
      for (final e in shapesByPage.entries) {
        if (e.key < 0 || e.key >= doc.pages.count) continue;
        final page = doc.pages[e.key];
        final g = page.graphics;
        final size = page.size;
        final rot = _rotationOf(page.rotation);
        for (final s in e.value) {
          Offset pt(int i) =>
              PdfOps.toPagePoint(s.points[i], s.points[i + 1], size, rot, dpi);
          final color = _pdfColor(s.color);
          final widthPt = (s.strokeWidth * 72 / dpi).clamp(0.5, 40.0);
          switch (s.kind) {
            case EditKind.redact:
              throw const DocException(
                  'Redaction must be applied with PdfOps.redact().');
            case EditKind.text:
              final lines = s.text.split('\n');
              final fs = s.fontSize * 72 / dpi;
              final f = await PdfOps.textFont(fs);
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

  /// Permanently redacts [boxes] by rasterizing only the affected pages and
  /// painting solid black over the selected areas. The replaced pages contain
  /// only pixels, so the covered text is no longer present in the PDF content
  /// stream. Unaffected pages keep their original text, links, annotations and
  /// form fields.
  ///
  /// [boxes] use the same display-pixel coordinates as [applyEdits] at [dpi].
  Future<Uint8List> _redactAreasImpl(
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
        : await PdfOps.unlock(bytes, password: password);
    final doc = await PdfOps.open(bytes, password: password);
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
            doc.pages.insert(pageIndex, pageSize, PdfOps._noMargins());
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

  /// Draws a signature PNG with its top-left at display (dx, dy), [widthPx]
  /// wide. Works on rotated pages too (the bitmap is pre-rotated).
  Future<Uint8List> _placeSignatureImpl(
    Uint8List bytes, {
    required int page,
    required Uint8List png,
    required double dx,
    required double dy,
    required double widthPx,
    String? password,
    double dpi = 144,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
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
      final a = PdfOps.toPagePoint(dx, dy, p.size, rot, dpi);
      final b = PdfOps.toPagePoint(dx + widthPx, dy + hPx, p.size, rot, dpi);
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

  /// Cryptographic signature with a .pfx / .p12 digital ID.
  Future<Uint8List> _signDigitallyImpl(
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
    final doc = await PdfOps.open(bytes, password: password);
    try {
      final p = doc.pages[page];
      final cert = PdfCertificate(pfx, pfxPassword);
      final rot = _rotationOf(p.rotation);
      final a = PdfOps.toPagePoint(dx, dy, p.size, rot, dpi);
      final b = PdfOps.toPagePoint(dx + 180, dy + 50, p.size, rot, dpi);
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

  /// Writes invisible text at [lines] (px of a [dpi] render) so the page
  /// becomes searchable and selectable. The caller OCRs the page in its
  /// *stored* orientation; [rotation] maps the boxes back onto the page.
  Future<Uint8List> _writeOcrLayerImpl(
    Uint8List bytes,
    int page,
    List<OcrTextBox> lines, {
    required int rotation,
    String? password,
    String? script,
    double dpi = 150,
  }) =>
      PdfOps.writeOcrLayers(
        bytes,
        {page: lines},
        rotations: {page: rotation},
        password: password,
        script: script,
        dpi: dpi,
      );

  /// Bakes OCR text for many pages in a single open/save cycle.

  /// Bakes OCR text for many pages in a single open/save cycle.
  Future<Uint8List> _writeOcrLayersImpl(
    Uint8List bytes,
    Map<int, List<OcrTextBox>> layers, {
    required Map<int, int> rotations,
    String? password,
    String? script,
    double dpi = 150,
  }) async {
    if (layers.isEmpty) return bytes;
    final doc = await PdfOps.open(bytes, password: password);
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
          final f = await PdfOps.textFont(fs, script: script);
          final a = PdfOps.toPagePoint(l.x, l.y, size, rotation, dpi);
          final c = PdfOps.toPagePoint(l.x + l.w, l.y + l.h, size, rotation, dpi);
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


