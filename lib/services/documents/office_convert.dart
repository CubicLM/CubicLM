// ignore_for_file: depend_on_referenced_packages
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:image/image.dart' as img;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../utils/slide_deck.dart';
import '../../utils/slide_pptx.dart';
import 'doc_models.dart';
import 'ocr_service.dart';
import 'office_io.dart';
import 'pdf_images.dart';
import 'pdf_ops.dart';

/// Office ↔ PDF and PDF → Office conversions.
class OfficeConvert {
  OfficeConvert._();

  static final _ink = PdfColor(28, 33, 41);
  static final _muted = PdfColor(107, 115, 127);

  /// Renders an [OfficeDoc] into a real PDF (headings, text, tables, images).
  static Future<Uint8List> toPdf(
    OfficeDoc doc, {
    String pageSize = 'a4',
    bool landscape = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final pdf = PdfDocument();
    final size = switch (pageSize) {
      'letter' => const Size(612, 792),
      'a5' => const Size(419.53, 595.28),
      _ => const Size(595.28, 841.89),
    };
    final page = landscape ? Size(size.height, size.width) : size;
    pdf.pageSettings.size = page;
    pdf.pageSettings.margins = PdfMargins()
      ..left = 48
      ..top = 48
      ..right = 48
      ..bottom = 48;
    const m = 48.0;
    var y = m;
    final width = page.width - m * 2;
    final bottom = page.height - m;

    PdfPage? current;
    PdfPage nextPage() {
      current = pdf.pages.add();
      y = m;
      return current!;
    }

    PdfPage curPage() => current ?? nextPage();

    void ensure(double h) {
      if (y + h > bottom) nextPage();
    }

    final normal = await PdfOps.textFont(11);
    for (var i = 0; i < doc.blocks.length; i++) {
      final b = doc.blocks[i];
      onProgress?.call(i + 1, doc.blocks.length);
      switch (b.kind) {
        case BlockKind.pageBreak:
          nextPage();
        case BlockKind.heading:
          final fs =
              b.level == 0 ? 22.0 : (22.0 - b.level * 2.0).clamp(12.0, 22.0);
          final f = await PdfOps.textFont(fs);
          final h = fs * 1.6;
          ensure(h + 12);
          curPage().graphics.drawString(
                b.text,
                f,
                brush: PdfSolidBrush(_ink),
                bounds: Rect.fromLTWH(m, y, width, h),
                format: PdfStringFormat(
                  lineAlignment: PdfVerticalAlignment.top,
                  wordWrap: PdfWordWrapType.word,
                ),
              );
          y += h + 8;
        case BlockKind.paragraph:
        case BlockKind.listItem:
          final prefix = b.kind == BlockKind.listItem ? '•  ' : '';
          final el = PdfTextElement(
            text: '$prefix${b.text}',
            font: normal,
            brush: PdfSolidBrush(_ink),
          );
          el.stringFormat = PdfStringFormat(lineSpacing: 3);
          final box = Rect.fromLTWH(
            m + (b.kind == BlockKind.listItem ? 8 : 0),
            y,
            width - (b.kind == BlockKind.listItem ? 8 : 0),
            (bottom - y).clamp(20, page.height),
          );
          if (box.height < 24) {
            nextPage();
          } else {
            final result = el.draw(page: curPage(), bounds: box);
            y = result != null ? result.bounds.bottom + 8 : y + 18;
          }
        case BlockKind.image:
          final imData = b.image;
          if (imData == null) break;
          try {
            final im = img.decodeImage(imData);
            if (im == null) break;
            final maxW = width.clamp(60.0, width);
            final iw = im.width.toDouble();
            final ih = im.height.toDouble();
            final k = iw > maxW ? maxW / iw : 1.0;
            final h = ih * k;
            if (h > bottom - y) nextPage();
            final availH = bottom - y;
            final kk = h > availH ? availH / h : k;
            curPage().graphics.drawImage(
                  PdfBitmap(imData),
                  Rect.fromLTWH(m, y, iw * kk, ih * kk),
                );
            y += ih * kk + 10;
          } catch (_) {}
        case BlockKind.table:
          if (b.table.isEmpty) break;
          if (b.label.isNotEmpty) {
            final f = await PdfOps.textFont(10);
            curPage().graphics.drawString(
                  b.label,
                  f,
                  brush: PdfSolidBrush(_muted),
                  bounds: Rect.fromLTWH(m, y, width, 16),
                );
            y += 18;
          }
          final cols =
              b.table.map((r) => r.length).reduce((a, c) => c > a ? c : a);
          if (cols == 0 || cols > 40) break;
          // Chunk rows so a table can flow without overflowing a page.
          const rowsPerChunk = 18;
          for (var start = 0; start < b.table.length; start += rowsPerChunk) {
            final chunk = b.table.skip(start).take(rowsPerChunk).toList();
            ensure(chunk.length * 22.0 + 12);
            final grid = PdfGrid();
            grid.columns.add(count: cols);
            grid.headers.add(1);
            for (var r = 0; r < chunk.length; r++) {
              final row = grid.rows.add();
              final hasHeader = start == 0 && r == 0;
              for (var c = 0; c < cols; c++) {
                row.cells[c].value = c < chunk[r].length ? chunk[r][c] : '';
                row.cells[c].stringFormat = PdfStringFormat(
                  alignment:
                      c == 0 ? PdfTextAlignment.left : PdfTextAlignment.left,
                );
              }
              if (hasHeader) {
                for (var c = 0; c < cols; c++) {
                  grid.headers[0].cells[c].value =
                      c < chunk[r].length ? chunk[r][c] : '';
                  grid.headers[0].cells[c].stringFormat = PdfStringFormat();
                }
              }
            }
            grid.style.cellPadding =
                PdfPaddings(left: 4, right: 4, top: 3, bottom: 3);
            grid.style.font = await PdfOps.textFont(8.5);
            final result = grid.draw(
              page: curPage(),
              bounds: Rect.fromLTWH(m, y, width, bottom - y),
            );
            y = (result?.bounds.bottom ?? bottom - 20) + 12;
          }
      }
    }
    pdf.compressionLevel = PdfCompressionLevel.normal;
    return Uint8List.fromList(await pdf.save());
  }

  /// OCR fallback for scanned PDFs (no selectable text): recognized page
  /// texts, or null when OCR is unavailable/finds nothing (Android/iOS).
  static Future<List<String>?> _ocrPages(
      Uint8List bytes, String? password) async {
    if (!await OcrService.available) return null;
    try {
      final r = await OcrService.recognize(bytes,
          password: password, buildPdf: false);
      if (r.pageTexts.every((t) => t.trim().isEmpty)) return null;
      return r.pageTexts;
    } catch (_) {
      return null;
    }
  }

  /// PDF → a [OfficeDoc] with one heading per page's title line.
  static Future<OfficeDoc> pdfToDoc(Uint8List bytes, {String? password}) async {
    final pdf = await PdfOps.open(bytes, password: password);
    try {
      final blocks = <OfficeBlock>[];
      final heights = <double>[];
      for (var p = 0; p < pdf.pages.count; p++) {
        final lines = PdfTextExtractor(pdf)
            .extractTextLines(startPageIndex: p, endPageIndex: p);
        for (final l in lines) {
          if (l.bounds.height > 0) heights.add(l.bounds.height);
        }
      }
      heights.sort();
      final median = heights.isEmpty ? 10.0 : heights[heights.length ~/ 2];
      for (var p = 0; p < pdf.pages.count; p++) {
        if (p > 0) blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
        var previousBottom = -1.0;
        final lines = PdfTextExtractor(pdf)
            .extractTextLines(startPageIndex: p, endPageIndex: p);
        for (var i = 0; i < lines.length; i++) {
          final l = lines[i];
          final text = l.text.trim();
          if (text.isEmpty) continue;
          final isTitle = i == 0 && l.bounds.height > median * 1.15;
          final isHeading = l.bounds.height > median * 1.4 && text.length < 90;
          final gap = previousBottom < 0 ? 0 : l.bounds.top - previousBottom;
          blocks.add(OfficeBlock(
            kind: isTitle || isHeading
                ? BlockKind.heading
                : (gap > median * 2.2
                    ? BlockKind.paragraph
                    : BlockKind.listItem),
            text: text,
            level: isTitle ? 1 : 2,
          ));
          previousBottom = l.bounds.bottom;
        }
      }
      if (blocks.isEmpty) {
        // Scanned PDF: recognize it instead of dead-ending (mobile only).
        final ocr = await _ocrPages(bytes, password);
        if (ocr == null) {
          throw const DocException(
              'No selectable text was found — scan it with OCR PDF first.');
        }
        for (var p = 0; p < ocr.length; p++) {
          if (p > 0) blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
          final lines = ocr[p]
              .split('\n')
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty)
              .toList();
          for (var i = 0; i < lines.length; i++) {
            blocks.add(OfficeBlock(
              kind: i == 0 ? BlockKind.heading : BlockKind.paragraph,
              text: lines[i],
              level: 1,
            ));
          }
        }
        return OfficeDoc(blocks, 'pdf');
      }
      try {
        final images = await PdfImageExtractor.extract(bytes);
        for (final im in images.take(5)) {
          blocks.add(OfficeBlock(kind: BlockKind.image, image: im.bytes));
        }
      } catch (_) {}
      return OfficeDoc(blocks, 'pdf');
    } finally {
      pdf.dispose();
    }
  }

  /// PDF → XLSX. Words are clustered into columns by their x position.
  static Future<Uint8List> pdfToXlsx(Uint8List bytes,
      {String? password}) async {
    final pdf = await PdfOps.open(bytes, password: password);
    try {
      final sheets = <String, List<List<String>>>{};
      for (var p = 0; p < pdf.pages.count; p++) {
        final lines = PdfTextExtractor(pdf)
            .extractTextLines(startPageIndex: p, endPageIndex: p);
        final words = <({double x, double y, String text})>[];
        final heights = <double>[];
        for (final l in lines) {
          if (l.bounds.height > 0) heights.add(l.bounds.height);
          for (final w in l.wordCollection) {
            words.add((x: w.bounds.left, y: l.bounds.top, text: w.text));
          }
        }
        if (words.isEmpty) continue;
        heights.sort();
        final median = heights[heights.length ~/ 2];
        final tol = (median * 1.6).clamp(8.0, 60.0);
        final xs = words.map((w) => w.x).toList()..sort();
        final centers = <double>[];
        for (final x in xs) {
          if (centers.isEmpty || x - centers.last > tol) {
            centers.add(x);
          }
        }
        final rowY = <double>[];
        for (final w in words) {
          if (rowY.isEmpty || (w.y - rowY.last).abs() > median * 0.6) {
            rowY.add(w.y);
          }
        }
        rowY.sort();
        final table = <List<String>>[];
        for (final y in rowY) {
          final rowWords = words
              .where((w) => (w.y - y).abs() <= median * 0.6)
              .toList()
            ..sort((a, b) => a.x.compareTo(b.x));
          final cells = List<String>.filled(centers.length, '');
          for (final w in rowWords) {
            var col = 0;
            var best = (w.x - centers[0]).abs();
            for (var c = 1; c < centers.length; c++) {
              final d = (w.x - centers[c]).abs();
              if (d < best) {
                best = d;
                col = c;
              }
            }
            cells[col] =
                cells[col].isEmpty ? w.text : '${cells[col]} ${w.text}';
          }
          while (cells.isNotEmpty && cells.last.isEmpty) {
            cells.removeLast();
          }
          if (cells.isNotEmpty) table.add(cells);
        }
        if (table.isNotEmpty) {
          sheets[pdf.pages.count == 1 ? 'Page 1' : 'Page ${p + 1}'] = table;
        }
      }
      if (sheets.isEmpty) {
        // Scanned PDF: OCR rows (wide gaps/tabs become cell boundaries).
        final ocr = await _ocrPages(bytes, password);
        if (ocr == null) {
          throw const DocException(
              'No selectable text was found — scan it with OCR PDF first.');
        }
        for (var p = 0; p < ocr.length; p++) {
          final rows = <List<String>>[];
          for (final line in ocr[p].split('\n')) {
            final cells = line
                .split(RegExp(r'\t|\s{2,}'))
                .map((c) => c.trim())
                .where((c) => c.isNotEmpty)
                .toList();
            if (cells.isNotEmpty) rows.add(cells);
          }
          if (rows.isNotEmpty) {
            sheets[ocr.length == 1 ? 'Page 1' : 'Page ${p + 1}'] = rows;
          }
        }
        if (sheets.isEmpty) {
          throw const DocException(
              'No selectable text was found — scan it with OCR PDF first.');
        }
      }
      return OfficeIO.writeXlsx(sheets);
    } finally {
      pdf.dispose();
    }
  }

  /// PDF → PPTX: one slide per page, largest first line becomes the title.
  static Future<Uint8List> pdfToPptx(
    Uint8List bytes, {
    String? password,
    bool visualPages = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final pdf = await PdfOps.open(bytes, password: password);
    try {
      final slides = <Slide>[];
      for (var p = 0; p < pdf.pages.count; p++) {
        if (visualPages) {
          final pngs = await PdfOps.rasterPages(
            bytes,
            pages: [p],
            dpi: 144,
            password: password,
          );
          slides.add(Slide(
            title: 'Page ${p + 1}',
            layout: 'fullimage',
            imageBytes: pngs.first,
          ));
          onProgress?.call(p + 1, pdf.pages.count);
          continue;
        }
        final lines = PdfTextExtractor(pdf)
            .extractTextLines(startPageIndex: p, endPageIndex: p);
        final text =
            lines.map((l) => l.text.trim()).where((t) => t.isNotEmpty).toList();
        String title = 'Page ${p + 1}';
        if (text.isNotEmpty) {
          var maxH = 0.0;
          var titleIdx = 0;
          for (var i = 0; i < lines.length && i < 6; i++) {
            final l = lines[i];
            if (l.bounds.height > maxH && l.text.trim().isNotEmpty) {
              maxH = l.bounds.height;
              titleIdx = i;
            }
          }
          title = text[titleIdx.clamp(0, text.length - 1)];
          if (title.length > 90) title = '${title.substring(0, 87)}…';
        }
        final points = text
            .where((t) => t != title)
            .map((t) => t.length > 220 ? '${t.substring(0, 217)}…' : t)
            .toList();
        slides.add(Slide(
          title: title,
          points:
              points.isEmpty ? ['(No selectable text on this page)'] : points,
          layout: 'bullets',
        ));
        onProgress?.call(p + 1, pdf.pages.count);
      }
      if (slides.isEmpty) throw const DocException('This PDF has no pages.');
      // Scanned pages: fill placeholders from OCR (best effort, mobile).
      if (!visualPages &&
          slides.any((s) =>
              s.points.length == 1 &&
              s.points.first == '(No selectable text on this page)')) {
        final ocr = await _ocrPages(bytes, password);
        if (ocr != null) {
          for (var i = 0; i < slides.length && i < ocr.length; i++) {
            if (slides[i].points.length != 1 ||
                slides[i].points.first !=
                    '(No selectable text on this page)') {
              continue;
            }
            final lines = ocr[i]
                .split('\n')
                .map((l) => l.trim())
                .where((l) => l.isNotEmpty)
                .toList();
            if (lines.isEmpty) continue;
            slides[i].title = lines.first.length > 90
                ? '${lines.first.substring(0, 87)}…'
                : lines.first;
            slides[i].points = lines.skip(1).toList();
          }
        }
      }
      return Uint8List.fromList(await deckToPptx('PDF Import', slides));
    } finally {
      pdf.dispose();
    }
  }

  /// Office text → PDF is [toPdf]; this is a convenience wrapper.
  static Future<Uint8List> officeToPdf(
    DocFile file, {
    String pageSize = 'a4',
    bool landscape = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final doc = await OfficeIO.read(file);
    return toPdf(doc,
        pageSize: pageSize, landscape: landscape, onProgress: onProgress);
  }
}
