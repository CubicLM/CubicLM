part of 'pdf_ops.dart';

  /// Counts signature dictionaries in a PDF. This is a presence check only;
  /// it does not validate the cryptographic signature or certificate.
  int _signatureCountImpl(Uint8List bytes) {
    final text = String.fromCharCodes(bytes);
    final ranges = RegExp(r'/ByteRange').allMatches(text).length;
    final contents = RegExp(r'/Contents').allMatches(text).length;
    return ranges < contents ? ranges : contents;
  }

  /// Flattens every page to an image, removing form fields and annotations.

  /// Flattens every page to an image, removing form fields and annotations.
  Future<Uint8List> _flattenImpl(
    Uint8List bytes, {
    String? password,
    double dpi = 144,
  }) async {
    final src = password == null || password.isEmpty
        ? bytes
        : await PdfOps.unlock(bytes, password: password);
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
        out.pageSettings.margins = PdfOps._noMargins();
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

  /// Compares two PDF files and returns a markdown text diff report.
  Future<String> _compareImpl(
    Uint8List bytes1,
    Uint8List bytes2, {
    String? password1,
    String? password2,
  }) async {
    final text1 = await PdfOps.extractText(bytes1, password: password1);
    final text2 = await PdfOps.extractText(bytes2, password: password2);
    final report = StringBuffer('# PDF Comparison Report\n\n');

    if (text1 == text2) {
      report.writeln('**Text**: Identical in both documents.\n');
    } else {
      report.writeln('**Text**: Different.');
      report.writeln('- Document 1: ${text1.length} chars');
      report.writeln('- Document 2: ${text2.length} chars\n');
    }

    report.writeln('## Visual page comparison (72 dpi)\n');
    final aPages = await PdfOps.rasterPages(bytes1, dpi: 72, password: password1);
    final bPages = await PdfOps.rasterPages(bytes2, dpi: 72, password: password2);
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

  /// Exports PDF page text/content as SVG vector graphics.
  Future<List<DocOutput>> _pdfToSvgImpl(
    Uint8List bytes, {
    String? password,
  }) async {
    final doc = await PdfOps.open(bytes, password: password);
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

