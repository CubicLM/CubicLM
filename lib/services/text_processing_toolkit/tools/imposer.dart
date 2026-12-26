part of '../../text_processing_toolkit_service.dart';

/// Print Imposer — tool implementation (imposer).

double _pdfMm(double mm) => mm * 72 / 25.4;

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsImposer() => [
        _file('file', 'PDF file'),
        _choice('layoutId', 'Imposition layout',
            'saddle-stitch|perfect-bound|cut-stack|signature-16|step-and-repeat|gang-run',
            def: 'saddle-stitch'),
        _choice('paperSizeId', 'Sheet paper', 'a4|letter|a3|a5', def: 'a4'),
        _choice('orientation', 'Orientation', 'landscape|portrait', def: 'landscape'),
        _num('marginMm', 'Margin (mm)', def: 5, min: 0, max: 30),
        _num('gutterMm', 'Gutter (mm)', def: 2, min: 0, max: 20),
        _num('creepMm', 'Creep (mm)', def: 0, min: 0, max: 10),
        _choice('scaling', 'Scaling', 'fit|actual', def: 'fit'),
      ];
