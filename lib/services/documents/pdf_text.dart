part of 'pdf_ops.dart';

  /// Everything the PDF can give as plain text ("" for scanned pages).
  Future<String> _extractTextImpl(Uint8List bytes, {String? password}) async {
    final doc = await PdfOps.open(bytes, password: password);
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

  final _unicodeFonts = <String, Uint8List?>{};
  final _fontLoading = <String, Future<Uint8List?>>{};

  /// A Unicode TrueType font for text drawn into PDFs (Helvetica only
  /// covers Latin-1). [script] selects CJK/Devanagari system fonts when
  /// available, then falls back to the default Unicode font and Helvetica.

  /// A Unicode TrueType font for text drawn into PDFs (Helvetica only
  /// covers Latin-1). [script] selects CJK/Devanagari system fonts when
  /// available, then falls back to the default Unicode font and Helvetica.
  Future<PdfFont> _textFontImpl(double size, {String? script}) async {
    final key = (script ?? 'default').toLowerCase();
    if (!_unicodeFonts.containsKey(key)) {
      _fontLoading[key] ??= PdfOps._loadUnicodeFont(key);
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

  /// Stamps a diagonal watermark text across all pages.
  Future<Uint8List> _watermarkImpl(
    Uint8List bytes, {
    required String text,
    double opacity = 0.25,
    double angle = -45,
    String position = 'center',
    int fontSize = 36,
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
    try {
      final font = await PdfOps.textFont(fontSize.toDouble());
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

  /// Updates PDF document information metadata.
  Future<Uint8List> _updateMetadataImpl(
    Uint8List bytes, {
    required String title,
    required String author,
    required String subject,
    required String keywords,
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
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

  /// Permanently redacts every text line containing [keyword].
  ///
  /// Matching lines are converted to redaction boxes and the affected pages
  /// are rasterized by [redactAreas], so the original text is removed from
  /// the PDF content stream rather than merely covered.
  Future<Uint8List> _redactImpl(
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
    final doc = await PdfOps.open(bytes, password: password);
    try {
      final extractor = PdfTextExtractor(doc);
      for (var i = 0; i < doc.pages.count; i++) {
        final size = doc.pages[i].size;
        final rotation = _rotationOf(doc.pages[i].rotation);
        final lines =
            extractor.extractTextLines(startPageIndex: i, endPageIndex: i);
        for (final line in lines) {
          if (!line.text.toLowerCase().contains(needle)) continue;
          final r = PdfOps.toDisplayRect(line.bounds, size, rotation, dpi);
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
    return PdfOps.redactAreas(bytes, boxes, dpi: dpi, password: password);
  }

  /// Replaces whole matching text lines with [replace].
  ///
  /// The affected pages are rasterized so the original line is removed from
  /// the content stream, then the replacement is drawn on the flattened page.
  /// This is a line-level editor, not a full rich-text layout editor.

  /// Replaces whole matching text lines with [replace].
  ///
  /// The affected pages are rasterized so the original line is removed from
  /// the content stream, then the replacement is drawn on the flattened page.
  /// This is a line-level editor, not a full rich-text layout editor.
  Future<Uint8List> _replaceTextLinesImpl(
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
    final scan = await PdfOps.open(bytes, password: password);
    try {
      final extractor = PdfTextExtractor(scan);
      for (var i = 0; i < scan.pages.count; i++) {
        final pageSize = scan.pages[i].size;
        final rotation = _rotationOf(scan.pages[i].rotation);
        final lines =
            extractor.extractTextLines(startPageIndex: i, endPageIndex: i);
        for (final line in lines) {
          if (!line.text.toLowerCase().contains(needle)) continue;
          final display = PdfOps.toDisplayRect(line.bounds, pageSize, rotation, dpi);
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
        : await PdfOps.unlock(bytes, password: password);
    final doc = await PdfOps.open(bytes, password: password);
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
            doc.pages.insert(pageIndex, pageSize, PdfOps._noMargins());
        replacement.graphics.drawImage(
          PdfBitmap(flat),
          Rect.fromLTWH(0, 0, pageSize.width, pageSize.height),
        );
        for (final m in matches[pageIndex]!) {
          replacement.graphics.drawString(
            replace,
            await PdfOps.textFont(m.size),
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
