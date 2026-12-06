/// Real slide-based PDF export (not a markdown dump).
///
/// Uses the `pdf` package to lay out every slide as a page sized by the
/// deck's slide-size choice (Traditional 16:9 or Tall 4:3; Fluid exports
/// as Traditional) with the deck theme, mirroring the canvas and PPTX
/// exporter layouts. Pure Dart + pdf widgets, so it is unit-testable.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'slide_deck.dart';

Future<List<int>> deckToPdf(
  String topic,
  List<Slide> slides, {
  SlideDeckTheme? theme,
  double aspect = 16 / 9,
}) async {
  final doc = pw.Document();
  final bg = _hex(theme?.backgroundColor ?? '#14141c');
  final primary = _hex(theme?.primaryColor ?? '#d97757');
  final text = _hex(theme?.textColor ?? '#f2f0ea');
  final tall = aspect < 1.6;
  const pageW = 960.0;
  final pageH = tall ? 720.0 : 540.0;

  for (final slide in slides) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageW, pageH, marginAll: 0),
        build: (context) => pw.Stack(children: [
          pw.Container(
            width: pageW,
            height: pageH,
            color: bg,
            padding: const pw.EdgeInsets.all(40),
            child: _slideBody(slide, primary, text),
          ),
          // Decorative picker shapes along the bottom edge.
          if (slide.widgets.any((w) => w['type'] == 'shape'))
            pw.Positioned(
              left: 24,
              bottom: 18,
              child: pw.Row(children: [
                for (final w
                    in slide.widgets.where((x) => x['type'] == 'shape'))
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(right: 10),
                    child: _pdfShape(w, primary),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }
  return doc.save();
}

PdfColor _hex(String value) {
  var v = value.replaceAll('#', '');
  if (v.length == 3) {
    v = v.split('').map((c) => '$c$c').join();
  }
  final intVal = int.tryParse(v, radix: 16) ?? 0x14141c;
  return PdfColor.fromInt(0xFF000000 | intVal);
}

pw.Widget _slideBody(Slide s, PdfColor primary, PdfColor text) {
  switch (s.layout) {
    case 'cover':
      return pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _title(s.title, primary, size: 40, center: true),
            if (s.subtitle.isNotEmpty) _subtitle(s.subtitle, text, center: true),
            if (s.points.isNotEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 18),
                child: pw.Text(s.points.join('  |  '),
                    style: pw.TextStyle(color: text, fontSize: 13)),
              ),
          ],
        ),
      );
    case 'section':
      return pw.Stack(children: [
        pw.Positioned(
          right: 0,
          top: -30,
          child: pw.Text('${s.sectionNo}',
              style: pw.TextStyle(
                  color: primary, fontSize: 120, fontWeight: pw.FontWeight.bold)),
        ),
        pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title(s.title, primary, size: 36),
              if (s.subtitle.isNotEmpty) _subtitle(s.subtitle, text),
            ],
          ),
        ),
      ]);
    case 'fullimage':
      return pw.Stack(children: [
        if (s.imageBytes != null && s.imageBytes!.isNotEmpty)
          pw.Positioned.fill(
            child: pw.Image(pw.MemoryImage(Uint8List.fromList(s.imageBytes!)),
                fit: pw.BoxFit.cover),
          ),
        pw.Positioned(
          left: 0,
          bottom: 0,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title(s.title, primary, size: 30),
              if (s.subtitle.isNotEmpty) _subtitle(s.subtitle, text),
            ],
          ),
        ),
      ]);
    case 'split':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 14),
        pw.Expanded(
          child: pw.Row(children: [
            pw.Expanded(child: _points(s.points, text)),
            if (s.imageBytes != null && s.imageBytes!.isNotEmpty)
              pw.Expanded(
                child: pw.Image(pw.MemoryImage(Uint8List.fromList(s.imageBytes!)),
                    fit: pw.BoxFit.cover),
              ),
          ]),
        ),
      ]);
    case 'bignumber':
    case 'stats':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 20),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            for (final stat in s.stats.take(4))
              pw.Column(children: [
                pw.Text(stat['value'] ?? '',
                    style: pw.TextStyle(
                        color: primary,
                        fontSize: 40,
                        fontWeight: pw.FontWeight.bold)),
                pw.Text(stat['label'] ?? '',
                    style: pw.TextStyle(color: text, fontSize: 13)),
              ]),
          ],
        ),
        if (s.points.isNotEmpty) pw.SizedBox(height: 16),
        if (s.points.isNotEmpty) _points(s.points, text),
      ]);
    case 'comparison':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 14),
        pw.Expanded(
          child: pw.Row(children: [
            for (var i = 0; i < s.columns.length && i < 2; i++)
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (i < s.columnsHeading.length)
                      pw.Text(s.columnsHeading[i],
                          style: pw.TextStyle(
                              color: primary,
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 6),
                    _points(s.columns[i], text),
                  ],
                ),
              ),
          ]),
        ),
      ]);
    case 'table':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(child: _table(s, primary, text)),
      ]);
    case 'process':
      if ((s.diagram ?? '').trim().isNotEmpty) {
        return pw.Column(children: [
          _title(s.title, primary),
          pw.SizedBox(height: 12),
          pw.Text(s.diagram!,
              style: pw.TextStyle(color: text, fontSize: 12)),
        ]);
      }
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(child: _steps(s, primary, text)),
      ]);
    case 'timeline':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(child: _steps(s, primary, text)),
      ]);
    case 'quote':
      return pw.Center(
        child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
          pw.Text('"${s.points.isNotEmpty ? s.points.first : s.title}"',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(color: text, fontSize: 26)),
          if (s.quoteAuthor.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 14),
              child: pw.Text('- ${s.quoteAuthor}',
                  style: pw.TextStyle(color: primary, fontSize: 15)),
            ),
        ]),
      );
    case 'chart':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(child: _chart(s, primary, text)),
      ]);
    case 'icongrid':
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(child: _grid(s, text)),
      ]);
    case 'team':
      final members = s.steps.isNotEmpty
          ? s.steps.take(4).toList()
          : s.points.take(4).map((p) {
              final idx = p.indexOf(':');
              return {
                'label': idx > 0 ? p.substring(0, idx).trim() : p.trim(),
                'sub': idx > 0 ? p.substring(idx + 1).trim() : '',
              };
            }).toList();
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 16),
        pw.Expanded(
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
            children: [
              for (final m in members)
                pw.Column(children: [
                  pw.Text(m['label'] ?? '',
                      style: pw.TextStyle(
                          color: primary,
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text(m['sub'] ?? '',
                      style: pw.TextStyle(color: text, fontSize: 11)),
                ]),
            ],
          ),
        ),
      ]);
    case 'pricing':
      final cols = s.columns.isNotEmpty
          ? s.columns
          : s.points.map((p) => [p]).toList();
      final headings = s.columnsHeading.isNotEmpty
          ? s.columnsHeading
          : const ['Basic', 'Pro', 'Enterprise'];
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 14),
        pw.Expanded(
          child: pw.Row(children: [
            for (var i = 0; i < headings.length.clamp(1, 3); i++)
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(headings[i],
                        style: pw.TextStyle(
                            color: primary,
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 6),
                    if (i < cols.length) _points(cols[i].take(6).toList(), text),
                  ],
                ),
              ),
          ]),
        ),
      ]);
    case 'faq':
      final faqs = s.steps.isNotEmpty
          ? s.steps.take(4).toList()
          : s.points.take(4).map((p) {
              final idx = p.indexOf('?');
              return {
                'label': idx >= 0 ? p.substring(0, idx + 1).trim() : p.trim(),
                'sub': idx >= 0 ? p.substring(idx + 1).trim() : '',
              };
            }).toList();
      return pw.Column(children: [
        _title(s.title, primary),
        pw.SizedBox(height: 12),
        pw.Expanded(
          child: pw.ListView(children: [
            for (final f in faqs) ...[
              pw.Text(f['label'] ?? '',
                  style: pw.TextStyle(
                      color: primary,
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold)),
              if ((f['sub'] ?? '').isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4, bottom: 10),
                  child: pw.Text(f['sub']!,
                      style: pw.TextStyle(color: text, fontSize: 12)),
                )
              else
                pw.SizedBox(height: 10),
            ],
          ]),
        ),
      ]);
    case 'showcase':
      return pw.Column(children: [
        if (s.imageBytes != null && s.imageBytes!.isNotEmpty)
          pw.Expanded(
            child: pw.Image(pw.MemoryImage(Uint8List.fromList(s.imageBytes!)),
                fit: pw.BoxFit.cover),
          )
        else if (s.imagePrompt.isNotEmpty)
          pw.Text('Image: ${s.imagePrompt}',
              style: pw.TextStyle(color: text, fontSize: 13)),
        pw.SizedBox(height: 14),
        _title(s.title, primary),
        pw.SizedBox(height: 8),
        _points(s.points.take(4).toList(), text),
      ]);
    default:
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _title(s.title, primary),
          if (s.subtitle.isNotEmpty) _subtitle(s.subtitle, text),
          pw.SizedBox(height: 10),
          pw.Expanded(child: _points(s.points, text)),
        ],
      );
  }
}

pw.Widget _title(String text, PdfColor color,
        {double size = 26, bool center = false}) =>
    pw.Text(text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
            color: color, fontSize: size, fontWeight: pw.FontWeight.bold));

pw.Widget _subtitle(String text, PdfColor color, {bool center = false}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.Text(text,
          textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
          style: pw.TextStyle(color: color, fontSize: 14)),
    );

pw.Widget _points(List<String> points, PdfColor text) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final p in points)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                  width: 6, height: 6, color: const PdfColor(0.85, 0.47, 0.34)),
              pw.SizedBox(width: 8),
              pw.Expanded(
                  child: pw.Text(p, style: pw.TextStyle(color: text, fontSize: 14))),
            ],
          ),
        ),
    ],
  );
}

pw.Widget _grid(Slide s, PdfColor text) {
  final cells = s.points.take(6).toList();
  return pw.GridView(
    crossAxisCount: 2,
    childAspectRatio: 3.2,
    children: [
      for (final p in cells)
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(p, style: pw.TextStyle(color: text, fontSize: 13)),
        ),
    ],
  );
}

pw.Widget _steps(Slide s, PdfColor primary, PdfColor text) {
  final steps = s.steps.isNotEmpty
      ? s.steps
      : s.points.map((p) => {'label': p, 'sub': ''}).toList();
  return pw.Column(children: [
    for (var i = 0; i < steps.length; i++)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Row(children: [
          pw.Container(
            width: 26,
            height: 26,
            color: primary,
            alignment: pw.Alignment.center,
            child: pw.Text('${i + 1}',
                style: const pw.TextStyle(color: PdfColor.fromInt(0xFFFFFFFF), fontSize: 13)),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(steps[i]['label'] ?? '',
                    style: pw.TextStyle(
                        color: text, fontSize: 15, fontWeight: pw.FontWeight.bold)),
                if ((steps[i]['sub'] ?? '').isNotEmpty)
                  pw.Text(steps[i]['sub']!,
                      style: pw.TextStyle(color: text, fontSize: 12)),
              ],
            ),
          ),
        ]),
      ),
  ]);
}

pw.Widget _table(Slide s, PdfColor primary, PdfColor text) {
  final rows = s.tableData.take(12).toList();
  return pw.Table(
    border: pw.TableBorder.all(color: primary, width: 0.6),
    children: [
      for (var r = 0; r < rows.length; r++)
        pw.TableRow(
          decoration: r == 0 ? pw.BoxDecoration(color: primary) : null,
          children: [
            for (final cell in rows[r])
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(cell,
                    style: pw.TextStyle(
                        color: r == 0 ? const PdfColor.fromInt(0xFFFFFFFF) : text,
                        fontSize: 12,
                        fontWeight:
                            r == 0 ? pw.FontWeight.bold : pw.FontWeight.normal)),
              ),
          ],
        ),
    ],
  );
}

pw.Widget _chart(Slide s, PdfColor primary, PdfColor text) {
  final data = s.chartData;
  final items = (data['items'] is List)
      ? (data['items'] as List).whereType<Map>().take(8).toList()
      : <Map>[];
  if (items.isEmpty) {
    return pw.Text('No chart data', style: pw.TextStyle(color: text));
  }
  final values = items.map((e) {
    final raw = (e['value'] ?? '0').toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(raw) ?? 0.0;
  }).toList();
  final maxV = values.fold<double>(0, (a, b) => a > b ? a : b);
  return pw.Column(children: [
    for (var i = 0; i < items.length; i++)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: pw.Row(children: [
          pw.SizedBox(
            width: 160,
            child: pw.Text((items[i]['label'] ?? '').toString(),
                style: pw.TextStyle(color: text, fontSize: 12)),
          ),
          pw.Container(
            width: 520 *
                (maxV <= 0 ? 0.05 : (values[i] / maxV).clamp(0.05, 1.0)),
            height: 16,
            color: primary,
          ),
          pw.SizedBox(width: 8),
          pw.Text((items[i]['value'] ?? '').toString(),
              style: pw.TextStyle(color: primary, fontSize: 12)),
        ]),
      ),
  ]);
}

/// One picker shape for PDF export (basic forms; exotic kinds fall back
/// to a rotated square so color/position still land on the page).
pw.Widget _pdfShape(Map<String, dynamic> w, PdfColor fallback) {
  final color = _hex((w['color'] ?? '#d97757').toString());
  final kind = (w['kind'] ?? 'rect').toString();
  const size = 18.0;
  switch (kind) {
    case 'circle':
      return pw.Container(
        width: size,
        height: size,
        decoration: pw.BoxDecoration(color: color, shape: pw.BoxShape.circle),
      );
    case 'diamond':
      return pw.Transform.rotate(
        angle: 0.785398,
        child: pw.Container(width: size * 0.72, height: size * 0.72, color: color),
      );
    default:
      return pw.Container(
        width: size,
        height: size,
        decoration: pw.BoxDecoration(
          color: color,
          borderRadius: pw.BorderRadius.circular(3),
        ),
      );
  }
}
