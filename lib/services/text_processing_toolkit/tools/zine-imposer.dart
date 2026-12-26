part of '../../text_processing_toolkit_service.dart';

/// Zine Imposer — tool implementation (zine-imposer).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsZineImposer() => [
        _file('images', 'Page images', imageOnly: true, multiple: true),
        _choice('foldId', 'Fold', 'mini-8|accordion-8|mini-16|accordion-16|single', def: 'mini-8'),
        _choice('paperSizeId', 'Paper', 'a4|letter|a3|a5', def: 'a4'),
        _bool('doubleSided', 'Double-sided'),
        _bool('split', 'Split pages'),
        _bool('bleed', 'Include bleed'),
        _num('dpi', 'DPI', def: 300, min: 72, max: 600),
      ];
