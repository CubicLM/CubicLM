part of '../text_processing_toolkit_service.dart';

/// PDF tools: preflight report, sheet imposition (booklets / signatures /
/// step-and-repeat) and mini-zine imposition from page images.
Future<TptResult?> _runTptPdfTool(String slug, Map<String, dynamic> v) async {
  switch (slug) {
    case 'pdf-preflight':
      return _pdfPreflight(v);
    case 'imposer':
      return _pdfImposer(v);
    case 'zine-imposer':
      return _pdfZineImposer(v);
  }
  return null;
}

const Map<String, List<double>> _pdfPaperSizes = {
  // width pt, height pt (portrait)
  'a5': [419.53, 595.28],
  'a4': [595.28, 841.89],
  'a3': [841.89, 1190.55],
  'letter': [612, 792],
};

double _pdfMm(double mm) => mm * 72 / 25.4;

List<double> _pdfSheetSize(String id, String orientation) {
  final base = _pdfPaperSizes[id.toLowerCase()] ?? _pdfPaperSizes['a4']!;
  if (orientation.toLowerCase() == 'portrait') return base;
  return [base[1], base[0]];
}

// ── PDF preflight ────────────────────────────────────────────────────────

TptResult _pdfPreflight(Map<String, dynamic> v) {
  final file = _requireFile(v, 'file', label: 'PDF file');
  final bytes = file.bytes;
  final errors = <String>[];
  final warnings = <String>[];
  late sf.PdfDocument doc;
  try {
    doc = sf.PdfDocument(inputBytes: bytes);
  } catch (e) {
    throw ArgumentError('Could not parse PDF: $e');
  }
  final pageCount = doc.pages.count;
  final sizes = <String, int>{};
  final extractor = sf.PdfTextExtractor(doc);
  var totalChars = 0;
  var emptyPages = 0;
  for (var i = 0; i < pageCount; i++) {
    final pageSize = doc.pages[i].size;
    final key = '${pageSize.width.toStringAsFixed(0)}×${pageSize.height.toStringAsFixed(0)} pt';
    sizes[key] = (sizes[key] ?? 0) + 1;
    var text = '';
    try {
      text = extractor.extractText(startPageIndex: i, endPageIndex: i);
    } catch (_) {}
    totalChars += text.runes.length;
    if (text.trim().isEmpty) emptyPages++;
  }
  final info = doc.documentInformation;
  final raw = latin1.decode(bytes);
  final fonts = RegExp(r'/BaseFont\s*/([A-Za-z0-9+\-]+)')
      .allMatches(raw)
      .map((m) => m[1]!)
      .toSet()
      .toList()
    ..sort();
  final hasImages = raw.contains('/Subtype /Image') || raw.contains('/Image');
  final hasTransparency = raw.contains('/SMask') || raw.contains('/CA ');
  final pdfVersionMatch = RegExp(r'%PDF-(\d\.\d)').firstMatch(raw);
  final encryptedHint = raw.contains('/Encrypt');
  if (encryptedHint) warnings.add('Document appears to be encrypted (/Encrypt present).');
  if (emptyPages == pageCount && pageCount > 0) {
    warnings.add('No extractable text found — pages may be scanned images or fully vector.');
  } else if (emptyPages > 0) {
    warnings.add('$emptyPages of $pageCount pages have no extractable text.');
  }
  if (pageCount == 0) errors.add('Document contains no pages.');
  if (!hasImages && totalChars == 0) {
    warnings.add('Neither text nor image XObjects detected in the raw file.');
  }
  if (hasTransparency) {
    warnings.add('Transparency detected (/SMask or CA) — ensure RIP/print supports it.');
  }
  final title = info.title.isNotEmpty ? info.title : '—';
  final author = info.author.isNotEmpty ? info.author : '—';
  final sb = StringBuffer();
  sb.writeln('PDF PREFLIGHT REPORT — ${file.name}');
  sb.writeln('─' * 56);
  sb.writeln('PDF version:    ${pdfVersionMatch?.group(1) ?? 'unknown'}');
  sb.writeln('File size:      ${bytes.length} bytes');
  sb.writeln('Pages:          $pageCount');
  sb.writeln('Title:          $title');
  sb.writeln('Author:         $author');
  sb.writeln('Extractable text: $totalChars characters across ${pageCount - emptyPages} pages ($emptyPages empty)');
  sb.writeln('Page sizes:');
  sizes.forEach((k, count) => sb.writeln('  • $k  ×$count'));
  sb.writeln('Fonts (raw scan): ${fonts.isEmpty ? 'none found (possibly subset/encoded differently)' : fonts.join(', ')}');
  sb.writeln('Images:         ${hasImages ? 'detected' : 'none detected in raw scan'}');
  sb.writeln('Transparency:   ${hasTransparency ? 'yes' : 'no'}');
  sb.writeln('Encrypted:      ${encryptedHint ? 'yes (flagged)' : 'no'}');
  if (errors.isNotEmpty) {
    sb.writeln('');
    sb.writeln('ERRORS:');
    for (final e in errors) {
      sb.writeln('  ✘ $e');
    }
  }
  if (warnings.isNotEmpty) {
    sb.writeln('');
    sb.writeln('WARNINGS:');
    for (final w in warnings) {
      sb.writeln('  ! $w');
    }
  }
  if (errors.isEmpty && warnings.isEmpty) {
    sb.writeln('');
    sb.writeln('No preflight issues detected.');
  }
  doc.dispose();
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Preflight: $pageCount pages, $totalChars extractable characters, ${fonts.length} fonts detected.',
    meta: {
      'pages': pageCount,
      'fonts': fonts,
      'chars': totalChars,
      'emptyPages': emptyPages,
      'errors': errors,
      'warnings': warnings,
    },
  );
}

// ── Imposer ──────────────────────────────────────────────────────────────

List<List<int>> _pdfImpositionSlots(String layoutId, int pageCount) {
  // Returns sheets; each sheet is a list of source page indices (0-based,
  // -1 = blank slot).
  List<int> padTo(List<int> pages, int multiple) {
    final out = [...pages];
    while (out.length % multiple != 0) {
      out.add(-1);
    }
    return out;
  }

  switch (layoutId) {
    case 'saddle-stitch':
    case 'perfect-bound':
      final padded = padTo(List.generate(pageCount, (i) => i), 4);
      final total = padded.length;
      final sheets = <List<int>>[];
      for (var i = 0; i < total ~/ 4; i++) {
        final front = [padded[total - 1 - i * 2], padded[i * 2]];
        final back = [padded[i * 2 + 1], padded[total - 2 - i * 2]];
        sheets.add(front);
        sheets.add(back);
      }
      return sheets;
    case 'cut-stack':
      final padded = padTo(List.generate(pageCount, (i) => i), 8);
      final sheets = <List<int>>[];
      for (var i = 0; i < padded.length; i += 8) {
        sheets.add(padded.sublist(i, i + 8));
      }
      return sheets;
    case 'signature-16':
      final padded = padTo(List.generate(pageCount, (i) => i), 16);
      final sheets = <List<int>>[];
      for (var s = 0; s < padded.length; s += 16) {
        final block = padded.sublist(s, s + 16);
        sheets.add([block[15], block[0], block[1], block[14]]);
        sheets.add([block[13], block[2], block[3], block[12]]);
        sheets.add([block[11], block[4], block[5], block[10]]);
        sheets.add([block[9], block[6], block[7], block[8]]);
      }
      return sheets;
    case 'step-and-repeat':
      return sheetsRepeat(pageCount, 4);
    case 'gang-run':
    default:
      return sheetsRepeat(pageCount, 6);
  }
}

List<List<int>> sheetsRepeat(int pageCount, int slots) {
  final sheets = <List<int>>[];
  for (var i = 0; i < pageCount; i++) {
    sheets.add(List.filled(slots, i));
  }
  return sheets;
}

int _pdfColsForLayout(String layoutId) => switch (layoutId) {
      'saddle-stitch' || 'perfect-bound' => 2,
      'signature-16' => 4,
      'cut-stack' => 4,
      'gang-run' => 3,
      _ => 2,
    };

int _pdfRowsForLayout(String layoutId) => switch (layoutId) {
      'saddle-stitch' || 'perfect-bound' => 1,
      'signature-16' => 1,
      'cut-stack' => 2,
      'gang-run' => 2,
      _ => 2,
    };

Future<TptResult> _pdfImposer(Map<String, dynamic> v) async {
  final file = _requireFile(v, 'file', label: 'PDF file');
  final layoutId = _s(v, 'layoutId', 'saddle-stitch');
  final paperSizeId = _s(v, 'paperSizeId', 'a4');
  final orientation = _s(v, 'orientation', 'landscape');
  final marginMm = _d(v, 'marginMm', 5);
  final gutterMm = _d(v, 'gutterMm', 2);
  final creepMm = _d(v, 'creepMm', 0);
  final scaling = _s(v, 'scaling', 'fit');

  late sf.PdfDocument source;
  try {
    source = sf.PdfDocument(inputBytes: file.bytes);
  } catch (e) {
    throw ArgumentError('Could not parse PDF: $e');
  }
  final pageCount = source.pages.count;
  if (pageCount == 0) {
    source.dispose();
    throw ArgumentError('Source PDF has no pages.');
  }
  final sheets = _pdfImpositionSlots(layoutId, pageCount);
  final cols = _pdfColsForLayout(layoutId);
  final rows = _pdfRowsForLayout(layoutId);
  final sheet = _pdfSheetSize(paperSizeId, orientation);
  final sheetW = sheet[0], sheetH = sheet[1];
  final margin = _pdfMm(marginMm.clamp(0, 50));
  final gutter = _pdfMm(gutterMm.clamp(0, 50));
  final output = sf.PdfDocument();
  output.pageSettings = sf.PdfPageSettings(
    Size(_pdfPaperSizes[paperSizeId.toLowerCase()]?[0] ?? 595.28,
        _pdfPaperSizes[paperSizeId.toLowerCase()]?[1] ?? 841.89),
    orientation.toLowerCase() == 'portrait'
        ? sf.PdfPageOrientation.portrait
        : sf.PdfPageOrientation.landscape,
  );
  final plan = StringBuffer();
  try {
    for (var s = 0; s < sheets.length; s++) {
      final slots = sheets[s];
      final page = output.pages.add();
      final cellW = (sheetW - margin * 2 - gutter * (cols - 1)) / cols;
      final cellH = (sheetH - margin * 2 - gutter * (rows - 1)) / rows;
      final slotLabels = <String>[];
      for (var idx = 0; idx < slots.length; idx++) {
        final srcIndex = slots[idx];
        final col = idx % cols;
        final row = idx ~/ cols;
        var x = margin + col * (cellW + gutter);
        final y = margin + row * (cellH + gutter);
        // Creep: shift right column outward progressively by sheet depth.
        if (layoutId == 'saddle-stitch' && creepMm > 0 && col == cols - 1) {
          x += _pdfMm(creepMm) * (s ~/ 2 + 1) * 0.5;
        }
        slotLabels.add(srcIndex < 0 ? 'blank' : 'p.${srcIndex + 1}');
        if (srcIndex < 0 || srcIndex >= pageCount) continue;
        final template = source.pages[srcIndex].createTemplate();
        final srcSize = source.pages[srcIndex].size;
        double w, h;
        if (scaling == 'actual') {
          w = srcSize.width;
          h = srcSize.height;
        } else {
          final scale = math.min(cellW / srcSize.width, cellH / srcSize.height);
          w = srcSize.width * scale;
          h = srcSize.height * scale;
        }
        final dx = x + (cellW - w) / 2;
        final dy = y + (cellH - h) / 2;
        page.graphics.drawPdfTemplate(template, Offset(dx, dy), Size(w, h));
      }
      plan.writeln('Sheet ${s + 1}: ${slotLabels.join(' | ')}');
    }
    final bytes = Uint8List.fromList(await output.save());
    final artifactName = _withExtension(_fileNameBase(file), 'pdf');
    final sb = StringBuffer();
    sb.writeln('IMPOSITION — $layoutId on ${paperSizeId.toUpperCase()} ($orientation)');
    sb.writeln('─' * 56);
    sb.writeln('Source pages: $pageCount');
    sb.writeln('Output sheets: ${sheets.length}');
    sb.writeln('Layout grid: $cols × $rows, scaling: $scaling');
    sb.writeln(propertySheetLine(marginMm, gutterMm, creepMm));
    sb.writeln('');
    sb.writeln('SHEET PLAN');
    sb.writeln(plan.toString().trimRight());
    return TptResult(
      output: sb.toString().trimRight(),
      detail: 'Imposed $pageCount pages into ${sheets.length} sheet${sheets.length == 1 ? '' : 's'} ($layoutId).',
      artifacts: [TptArtifact(name: 'imposed-$artifactName', bytes: bytes, mime: 'application/pdf')],
      meta: {'sheets': sheets.length, 'sourcePages': pageCount, 'layout': layoutId},
    );
  } finally {
    output.dispose();
    source.dispose();
  }
}

String propertySheetLine(double marginMm, double gutterMm, double creepMm) =>
    'Margin ${marginMm}mm · gutter ${gutterMm}mm · creep ${creepMm}mm';

// ── Zine imposer ─────────────────────────────────────────────────────────

Future<TptResult> _pdfZineImposer(Map<String, dynamic> v) async {
  final files = _fs(v, 'images');
  if (files.isEmpty) throw ArgumentError('Add at least one page image.');
  if (files.length > 32) throw ArgumentError('Zine imposer supports up to 32 page images.');
  final foldId = _s(v, 'foldId', 'mini-8');
  final paperSizeId = _s(v, 'paperSizeId', 'a4');
  final doubleSided = _b(v, 'doubleSided');
  final split = _b(v, 'split');
  final bleed = _b(v, 'bleed');
  final dpi = _i(v, 'dpi', 300).clamp(72, 600);

  final cols = switch (foldId) {
    'mini-16' || 'accordion-16' => 4,
    _ => 4,
  };
  final rows = switch (foldId) {
    'single' => 1,
    'mini-16' || 'accordion-16' => 4,
    _ => 2,
  };
  final perSheet = cols * rows;
  final sheet = _pdfSheetSize(paperSizeId, 'landscape');
  final pageW = sheet[0];
  final pageH = sheet[1];
  final margin = bleed ? 0.0 : 18.0;
  final cellW = (pageW - margin * 2) / cols;
  final cellH = (pageH - margin * 2) / rows;

  // Page order mapping for a mini zine (front sheet reads right-to-left
  // on the top row after folding).
  List<int> orderFor(int start, int count, int slots) {
    final out = <int>[];
    if (foldId.startsWith('accordion')) {
      for (var i = 0; i < slots; i++) {
        out.add(start + i < count ? start + i : -1);
      }
      return out;
    }
    if (foldId == 'single') {
      return [start < count ? start : -1];
    }
    // Mini zine: top row reversed, bottom row forward (approx. fold plan).
    final topCount = slots ~/ 2;
    for (var i = slots - 1; i >= topCount; i--) {
      out.add(start + i < count ? start + i : -1);
    }
    for (var i = 0; i < topCount; i++) {
      out.add(start + i < count ? start + i : -1);
    }
    return out;
  }

  final doc = pw.Document();
  final plan = StringBuffer();
  var start = 0;
  var sheetNo = 0;
  while (start < files.length || sheetNo == 0) {
    sheetNo++;
    final order = orderFor(start, files.length, perSheet);
    final labels = order.map((i) => i < 0 ? 'blank' : 'p.${i + 1}').toList();
    plan.writeln('Sheet $sheetNo ($cols×$rows): ${labels.join(' | ')}');
    doc.addPage(
      pw.Page(
        pageFormat: pdf.PdfPageFormat(pageW, pageH),
        margin: pw.EdgeInsets.all(margin),
        build: (context) {
          final widgets = <pw.Widget>[];
          for (var r = 0; r < rows; r++) {
            final rowWidgets = <pw.Widget>[];
            for (var c = 0; c < cols; c++) {
              final idx = r * cols + c;
              final srcIndex = idx < order.length ? order[idx] : -1;
              pw.Widget cell;
              if (srcIndex < 0 || srcIndex >= files.length) {
                cell = pw.Container(
                  width: cellW,
                  height: cellH,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: pdf.PdfColors.grey300, width: 0.5),
                  ),
                );
              } else {
                final image = files[srcIndex];
                img.Image? decoded;
                try {
                  decoded = img.decodeImage(image.bytes);
                } catch (_) {}
                if (decoded == null) {
                  cell = pw.Container(
                    width: cellW,
                    height: cellH,
                    child: pw.Center(child: pw.Text('p.${srcIndex + 1}')),
                  );
                } else {
                  final resized = img.copyResize(decoded,
                      width: ((cellW / 72) * dpi).round().clamp(16, 2400),
                      height: ((cellH / 72) * dpi).round().clamp(16, 2400));
                  final png = img.encodePng(resized);
                  cell = pw.Image(
                    pw.MemoryImage(png),
                    width: cellW,
                    height: cellH,
                    fit: pw.BoxFit.contain,
                  );
                }
              }
              rowWidgets.add(pw.SizedBox(width: cellW, height: cellH, child: cell));
            }
            widgets.add(pw.Row(children: rowWidgets));
          }
          return pw.Column(children: widgets);
        },
      ),
    );
    start += perSheet;
    if (split) break;
    if (start >= files.length) break;
  }

  return await _pdfZineFinish(doc, files, foldId, doubleSided, bleed, dpi, plan);
}

Future<TptResult> _pdfZineFinish(
  pw.Document doc,
  List<TptFileData> files,
  String foldId,
  bool doubleSided,
  bool bleed,
  int dpi,
  StringBuffer plan,
) async {
  final bytes = await doc.save();
  final sb = StringBuffer();
  sb.writeln('ZINE IMPOSITION — $foldId');
  sb.writeln('─' * 56);
  sb.writeln('Page images: ${files.length}');
  sb.writeln('Double-sided: $doubleSided · bleed: $bleed · $dpi DPI render');
  sb.writeln('');
  sb.writeln(plan.toString().trimRight());
  sb.writeln('');
  sb.writeln('Print the sheet, cut along the guides, fold, and glue the two outer panels to close the zine. Top-row order is mirrored for the classic mini fold.');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Zine PDF generated from ${files.length} page images ($foldId).',
    artifacts: [TptArtifact(name: 'zine.pdf', bytes: bytes, mime: 'application/pdf')],
    meta: {'pages': files.length, 'fold': foldId},
  );
}
