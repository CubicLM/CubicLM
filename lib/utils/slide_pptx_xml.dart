part of 'slide_pptx.dart';

String _escapeXml(String text) {
  return text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
}

String _textBox(int id, String text, int x, int y, int cx, int cy, {int fontSize = 2400, String align = "l", bool bold = false, String color = "F2F0EA"}) {
  final bld = bold ? ' b="1"' : '';
  return '''
<p:sp>
  <p:nvSpPr><p:cNvPr id="$id" name="TextBox"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
  </p:spPr>
  <p:txBody>
    <a:bodyPr wrap="square" rtlCol="0"><a:spAutoFit/></a:bodyPr>
    <a:lstStyle/>
    <a:p>
      <a:pPr algn="$align"/>
      <a:r>
        <a:rPr lang="en-US" sz="$fontSize"$bld><a:solidFill><a:srgbClr val="$color"/></a:solidFill></a:rPr>
        <a:t>${_escapeXml(text)}</a:t>
      </a:r>
    </a:p>
  </p:txBody>
</p:sp>
''';
}

String _bulletList(int id, List<String> items, int x, int y, int cx, int cy, {int fontSize = 2400, String color = "F2F0EA"}) {
  final buffer = StringBuffer();
  buffer.write('''
<p:sp>
  <p:nvSpPr><p:cNvPr id="$id" name="List"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
  </p:spPr>
  <p:txBody>
    <a:bodyPr wrap="square" rtlCol="0"/>
    <a:lstStyle/>
''');

  for (final item in items) {
    buffer.write('''
    <a:p>
      <a:pPr marL="342900" indent="-342900">
        <a:buFont typeface="Arial"/>
        <a:buChar char="•"/>
      </a:pPr>
      <a:r>
        <a:rPr lang="en-US" sz="$fontSize"><a:solidFill><a:srgbClr val="$color"/></a:solidFill></a:rPr>
        <a:t>${_escapeXml(item)}</a:t>
      </a:r>
    </a:p>
''');
  }

  buffer.write('''
  </p:txBody>
</p:sp>
''');
  return buffer.toString();
}

String _solidRect(int id, String fillColor, int x, int y, int cx, int cy, {String? lineColor}) {
  final ln = lineColor == null
      ? '<a:ln><a:noFill/></a:ln>'
      : '<a:ln><a:solidFill><a:srgbClr val="$lineColor"/></a:solidFill></a:ln>';
  return '''
<p:sp>
  <p:nvSpPr><p:cNvPr id="$id" name="Rect"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
    <a:solidFill><a:srgbClr val="$fillColor"/></a:solidFill>
    $ln
  </p:spPr>
  <p:txBody>
    <a:bodyPr wrap="none"><a:spAutoFit/></a:bodyPr>
    <a:lstStyle/>
    <a:p><a:endParaRPr lang="en-US"/></a:p>
  </p:txBody>
</p:sp>
''';
}

/// Straight connector segment for native line charts (editable in PPT).
String _connector(int id, int x1, int y1, int x2, int y2, String color) {
  final flipH = x2 < x1 ? ' flipH="1"' : '';
  final flipV = y2 < y1 ? ' flipV="1"' : '';
  final ox = x2 < x1 ? x2 : x1;
  final oy = y2 < y1 ? y2 : y1;
  final w = (x2 - x1).abs();
  final h = (y2 - y1).abs();
  return '''
<p:cxnSp>
  <p:nvCxnSpPr><p:cNvPr id="$id" name="Line segment"/><p:cNvCxnSpPr/><p:nvPr/></p:nvCxnSpPr>
  <p:spPr>
    <a:xfrm$flipH$flipV><a:off x="$ox" y="$oy"/><a:ext cx="$w" cy="$h"/></a:xfrm>
    <a:prstGeom prst="straightConnector1"><a:avLst/></a:prstGeom>
    <a:ln w="38100"><a:solidFill><a:srgbClr val="$color"/></a:solidFill></a:ln>
  </p:spPr>
</p:cxnSp>
''';
}

String _imageRect(int id, int imageRId, int x, int y, int cx, int cy) {
  return '''
<p:pic>
  <p:nvPicPr>
    <p:cNvPr id="$id" name="Picture"/>
    <p:cNvPicPr>
      <a:picLocks noChangeAspect="1"/>
    </p:cNvPicPr>
    <p:nvPr/>
  </p:nvPicPr>
  <p:blipFill>
    <a:blip r:embed="rId$imageRId"/>
    <a:stretch><a:fillRect/></a:stretch>
  </p:blipFill>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
  </p:spPr>
</p:pic>
''';
}

List<int> _buildSlide(Slide slide, int? imageId,
    {bool hasLogo = false, int cxW = 12192000, int cyH = 6858000}) {
  final buffer = StringBuffer();
  buffer.write('''<?xml version="1.0" encoding="UTF-8"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:spTree>
      <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
      <p:grpSpPr/>
''');

  int spId = 2;
  // Common dims (page geometry from the deck's slide-size choice).
  const margin = 800000;

  if (hasLogo) {
    // The logo will be at a specific rId. We'll handle rId assignment in _buildSlideRels.
    // Let's assume logo is rId4 or similar if others are present.
    // To be safe, we'll use a high rId like rId10 for the logo if it exists.
    buffer.write(_imageRect(spId++, 10, cxW - 1200000, 200000, 1000000, 400000));
  }

  switch (slide.layout) {
    case 'title':
      buffer.write(_textBox(spId++, slide.title, margin, 2000000, cxW - margin*2, 1000000, fontSize: 5400, align: "ctr", bold: true, color: "D97757"));
      if (slide.subtitle.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.subtitle, margin, 3200000, cxW - margin*2, 1000000, fontSize: 2800, align: "ctr"));
      }
      break;

    case 'bullets':
    case 'timeline':
    case 'summary': // Can share standard layout structure
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      var bodyY = margin + 1200000;
      if (slide.subtitle.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.subtitle, margin, bodyY, cxW - margin*2, 600000, fontSize: 2400, color: "B8B2A6"));
        bodyY += 700000;
      }
      var bodyPts = slide.points;
      if (slide.layout == 'timeline') {
        bodyPts = slide.steps.isNotEmpty
            ? slide.steps
                .map((s) => '${s['label']}: ${s['sub']}')
                .toList()
            : [for (var i = 0; i < slide.points.length; i++) '${i + 1}. ${slide.points[i]}'];
      } else if (slide.layout == 'summary') {
        bodyPts = slide.points.map((p) => '✓ $p').toList();
      }
      buffer.write(_bulletList(spId++, bodyPts, margin, bodyY, cxW - margin*2, cyH - bodyY - margin, fontSize: 2800));
      break;

    case 'image':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      int leftW = (cxW - margin*3) ~/ 2;
      buffer.write(_bulletList(spId++, slide.points, margin, margin + 1200000, leftW, cyH - margin*2 - 1200000, fontSize: 2400));
      if (imageId != null) {
        // rId for image usually is next after slide layout, so rId2 (if notes don't conflict, wait, we set it specifically in rels)
        buffer.write(_imageRect(spId++, 2, margin*2 + leftW, margin + 1200000, leftW, cyH - margin*2 - 1200000));
      } else {
        buffer.write(_textBox(spId++, "Image Placeholder\n${slide.imagePrompt}", margin*2 + leftW, margin + 1200000, leftW, cyH - margin*2 - 1200000, fontSize: 2000, align: "ctr"));
      }
      break;

    case 'quote':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      buffer.write(_textBox(spId++, '"${slide.points.isNotEmpty ? slide.points.first : ""}"', margin, 2500000, cxW - margin*2, 2000000, fontSize: 4000, align: "ctr"));
      if (slide.quoteAuthor.isNotEmpty) {
        buffer.write(_textBox(spId++, "- ${slide.quoteAuthor}", margin, 4500000, cxW - margin*2, 1000000, fontSize: 2400, align: "ctr", color: "D97757"));
      }
      break;

    case 'comparison':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      int halfW = (cxW - margin*3) ~/ 2;
      if (slide.columnsHeading.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.columnsHeading[0], margin, margin + 1100000, halfW, 500000, fontSize: 2400, bold: true, color: "D97757"));
      }
      if (slide.columnsHeading.length > 1) {
        buffer.write(_textBox(spId++, slide.columnsHeading[1], margin*2 + halfW, margin + 1100000, halfW, 500000, fontSize: 2400, bold: true, color: "D97757"));
      }
      if (slide.columns.isNotEmpty) {
        buffer.write(_bulletList(spId++, slide.columns[0], margin, margin + 1700000, halfW, cyH - margin*2 - 1700000, fontSize: 2400));
      }
      if (slide.columns.length > 1) {
        buffer.write(_bulletList(spId++, slide.columns[1], margin*2 + halfW, margin + 1700000, halfW, cyH - margin*2 - 1700000, fontSize: 2400));
      }
      break;

    case 'stats':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      if (slide.stats.isNotEmpty) {
        int statCount = slide.stats.length;
        int statW = (cxW - margin * (statCount + 1)) ~/ statCount;
        for (int i = 0; i < statCount; i++) {
          int x = margin + (margin + statW) * i;
          buffer.write(_textBox(spId++, slide.stats[i]['value'] ?? '', x, 2500000, statW, 1000000, fontSize: 6000, align: "ctr", bold: true, color: "D97757"));
          buffer.write(_textBox(spId++, slide.stats[i]['label'] ?? '', x, 3800000, statW, 1000000, fontSize: 2400, align: "ctr"));
        }
      }
      break;

    case 'chart':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final chartData = slide.chartData;
      if (chartData.isNotEmpty && chartData['items'] is List) {
        final items = (chartData['items'] as List).whereType<Map>().take(8).toList();
        final type = (chartData['type'] ?? 'bar').toString();
        // Parse numeric values for scaling
        final vals = items.map((e) {
          final raw = (e['value'] ?? '0').toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
          return double.tryParse(raw) ?? 0.0;
        }).toList();
        final maxV = vals.fold<double>(0, (a, b) => b > a ? b : a);
        if (type == 'bar' && items.isNotEmpty && maxV > 0) {
          // Visual horizontal bars: label | bar | value
          const barAreaX = 3200000;
          final barAreaW = cxW - margin - barAreaX;
          const rowH = 550000;
          const gap = 150000;
          int y0 = 2000000;
          for (int i = 0; i < items.length; i++) {
            final label = (items[i]['label'] ?? '').toString();
            final value = (items[i]['value'] ?? '').toString();
            final w = ((vals[i] / maxV) * barAreaW).toInt().clamp(200000, barAreaW);
            final y = y0 + i * (rowH + gap);
            buffer.write(_textBox(spId++, label, margin, y, barAreaX - margin - 200000, rowH, fontSize: 2200));
            buffer.write(_solidRect(spId++, 'D97757', barAreaX, y + 80000, w, rowH - 160000));
            buffer.write(_textBox(spId++, value, barAreaX + w + 200000, y, cxW - margin - barAreaX - w - 200000, rowH, fontSize: 2200, bold: true, color: "D97757"));
          }
        } else if (type == 'donut' && items.isNotEmpty && maxV > 0) {
          // Native editable donut: one blockArc autoshape per segment.
          const palette = ['D97757', '4ADE80', '60A5FA', 'A78BFA', 'EAB308', 'F472B6', '2DD4BF', 'FB923C'];
          final total = vals.fold<double>(0, (a, b) => a + b);
          const boxX = margin;
          const boxY = margin + 1500000;
          const boxS = 3400000;
          var startDeg = -90.0;
          for (var i = 0; i < items.length; i++) {
            if (vals[i] <= 0 || total <= 0) continue;
            final sweep = vals[i] / total * 360;
            final endDeg = startDeg + sweep;
            final color = palette[i % palette.length];
            final a1 = (startDeg * 60000).round();
            final a2 = (endDeg * 60000).round();
            buffer.write('''
      <p:sp><p:nvSpPr><p:cNvPr id="${spId++}" name="Donut segment ${items[i]['label']}"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x="$boxX" y="$boxY"/><a:ext cx="$boxS" cy="$boxS"/></a:xfrm><a:prstGeom prst="blockArc"><a:avLst><a:gd name="adj1" fmla="val $a1"/><a:gd name="adj2" fmla="val $a2"/><a:gd name="adj3" fmla="val 28000"/></a:avLst></a:prstGeom><a:solidFill><a:srgbClr val="$color"/></a:solidFill></p:spPr></p:sp>''');
            startDeg = endDeg;
          }
          var ly = boxY + 200000;
          for (var i = 0; i < items.length; i++) {
            final label = (items[i]['label'] ?? '').toString();
            final value = (items[i]['value'] ?? '').toString();
            buffer.write(_solidRect(spId++, palette[i % palette.length], boxX + boxS + 300000, ly + 60000, 300000, 300000));
            buffer.write(_textBox(spId++, '$label: $value', boxX + boxS + 750000, ly, cxW - margin*2 - boxS - 750000, 500000, fontSize: 2400));
            ly += 620000;
          }
        } else if (type == 'line' && items.isNotEmpty && maxV > 0) {
          // Native editable line: connector segments + point dots.
          const lineColor = 'D97757';
          const areaX = margin;
          final areaW = cxW - margin * 2;
          final baseY = cyH - margin - 700000;
          const topY = margin + 1800000;
          final stepX = items.length == 1 ? areaW : areaW ~/ (items.length - 1);
          final pts = <(int, int)>[
            for (var i = 0; i < items.length; i++)
              (
                areaX + stepX * i,
                (baseY - ((vals[i] / maxV) * (baseY - topY))).round(),
              ),
          ];
          for (var i = 1; i < pts.length; i++) {
            buffer.write(_connector(spId++, pts[i - 1].$1, pts[i - 1].$2, pts[i].$1, pts[i].$2, lineColor));
          }
          for (var i = 0; i < pts.length; i++) {
            buffer.write(_textBox(spId++, (items[i]['label'] ?? '').toString(), pts[i].$1 - 700000, baseY + 180000, 1400000, 400000, fontSize: 2000, align: "ctr"));
            buffer.write(_textBox(spId++, (items[i]['value'] ?? '').toString(), pts[i].$1 - 700000, pts[i].$2 - 650000, 1400000, 400000, fontSize: 2200, align: "ctr", bold: true, color: lineColor));
          }
        } else {
          // Non-numeric or unknown type: structured labeled list
          buffer.write(_textBox(spId++, '[$type chart]', margin, 1500000, cxW - margin*2, 500000, fontSize: 2000, align: "ctr", color: "8E8B85"));
          int idx = 0;
          for (final item in items) {
            final label = (item['label'] ?? '').toString();
            final value = (item['value'] ?? '').toString();
            buffer.write(_textBox(spId++, '$label: $value', margin, 2200000 + idx * 600000, cxW - margin*2, 500000, fontSize: 2600, align: "ctr"));
            idx++;
          }
        }
      }
      break;

    case 'cover':
      // Gamma-style cover: centered hero title + subtitle + meta line.
      if (imageId != null) {
        buffer.write(_imageRect(spId++, 2, 0, 0, cxW, cyH));
      }
      buffer.write(_textBox(spId++, slide.title, margin, 2200000, cxW - margin*2, 1400000, fontSize: 5400, align: "ctr", bold: true, color: "D97757"));
      if (slide.subtitle.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.subtitle, margin, 3700000, cxW - margin*2, 900000, fontSize: 2800, align: "ctr"));
      }
      if (slide.points.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.points.join('  ·  '), margin, 5000000, cxW - margin*2, 700000, fontSize: 2000, align: "ctr", color: "B8B2A6"));
      }
      break;

    case 'section':
      buffer.write(_textBox(spId++, slide.title, margin, 2400000, cxW - margin*3, 1400000, fontSize: 4800, bold: true, color: "D97757"));
      if (slide.subtitle.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.subtitle, margin, 3900000, cxW - margin*3, 900000, fontSize: 2600, color: "B8B2A6"));
      }
      if (slide.sectionNo > 0) {
        buffer.write(_textBox(spId++, '${slide.sectionNo}', cxW - 3200000, 1800000, 2400000, 2400000, fontSize: 12000, align: "r", bold: true, color: "3A3A46"));
      }
      break;

    case 'icongrid':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final cells = slide.points.take(6).toList();
      final cols = cells.length <= 2 ? cells.length : 2;
      final cellW = (cxW - margin * (cols + 1)) ~/ (cols == 0 ? 1 : cols);
      for (var i = 0; i < cells.length; i++) {
        final col = cols <= 1 ? 0 : i % 2;
        final row = cols <= 1 ? i : i ~/ 2;
        final x = margin + col * (cellW + margin);
        final y = margin + 1400000 + row * 1300000;
        buffer.write(_solidRect(spId++, 'D97757', x, y + 120000, 140000, 140000));
        buffer.write(_textBox(spId++, cells[i], x + 260000, y, cellW - 260000, 1100000, fontSize: 2200));
      }
      break;

    case 'bignumber':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final stats = slide.stats.take(4).toList();
      if (stats.isNotEmpty) {
        final statW = (cxW - margin * (stats.length + 1)) ~/ stats.length;
        for (var i = 0; i < stats.length; i++) {
          final x = margin + (margin + statW) * i;
          buffer.write(_textBox(spId++, stats[i]['value'] ?? '', x, 2300000, statW, 1400000, fontSize: 7200, align: "ctr", bold: true, color: "D97757"));
          buffer.write(_textBox(spId++, stats[i]['label'] ?? '', x, 3900000, statW, 1000000, fontSize: 2400, align: "ctr"));
        }
      }
      if (slide.points.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.points.join(' '), margin, 5300000, cxW - margin*2, 900000, fontSize: 2400, align: "ctr", color: "B8B2A6"));
      }
      break;

    case 'split':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final leftW = (cxW - margin*3) ~/ 2;
      buffer.write(_bulletList(spId++, slide.points, margin, margin + 1200000, leftW, cyH - margin*2 - 1200000, fontSize: 2400));
      if (imageId != null) {
        buffer.write(_imageRect(spId++, 2, margin*2 + leftW, margin + 1200000, leftW, cyH - margin*2 - 1200000));
      } else if (slide.imagePrompt.isNotEmpty) {
        buffer.write(_textBox(spId++, "Image: ${slide.imagePrompt}", margin*2 + leftW, margin + 1200000, leftW, cyH - margin*2 - 1200000, fontSize: 2000, align: "ctr", color: "8E8B85"));
      }
      break;

    case 'fullimage':
      if (imageId != null) {
        buffer.write(_imageRect(spId++, 2, 0, 0, cxW, cyH));
      }
      buffer.write(_textBox(spId++, slide.title, margin, cyH - 1800000, cxW - margin*2, 900000, fontSize: 4000, bold: true, color: "D97757"));
      if (slide.subtitle.isNotEmpty) {
        buffer.write(_textBox(spId++, slide.subtitle, margin, cyH - 900000, cxW - margin*2, 600000, fontSize: 2400, color: "B8B2A6"));
      }
      break;

    case 'process':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      if ((slide.diagram ?? '').trim().isNotEmpty) {
        // Mermaid source as an editable text box (PowerPoint has no
        // Mermaid renderer; the on-device canvas draws it properly).
        buffer.write(_textBox(spId++, slide.diagram!, margin, margin + 1200000, cxW - margin*2, cyH - margin*2 - 1200000, fontSize: 2000));
        break;
      }
      final steps = slide.steps.isNotEmpty
          ? slide.steps.take(6).toList()
          : slide.points.take(6).map((p) => {'label': p, 'sub': ''}).toList();
      for (var i = 0; i < steps.length; i++) {
        final y = margin + 1300000 + i * 800000;
        buffer.write(_solidRect(spId++, 'D97757', margin, y + 60000, 360000, 360000));
        buffer.write(_textBox(spId++, '${i + 1}', margin, y + 60000, 360000, 360000, fontSize: 2000, align: "ctr", bold: true, color: "FFFFFF"));
        buffer.write(_textBox(spId++, steps[i]['label'] ?? '', margin + 520000, y, cxW - margin*2 - 520000, 500000, fontSize: 2600, bold: true));
        final sub = steps[i]['sub'] ?? '';
        if (sub.isNotEmpty) {
          buffer.write(_textBox(spId++, sub, margin + 520000, y + 420000, cxW - margin*2 - 520000, 400000, fontSize: 2000, color: "B8B2A6"));
        }
      }
      break;

    case 'table':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final rows = slide.tableData.take(12).toList();
      if (rows.isNotEmpty) {
        final colCount = rows.map((r) => r.length).fold<int>(1, (a, b) => a > b ? a : b);
        final colW = (cxW - margin*2) ~/ colCount;
        for (var r = 0; r < rows.length; r++) {
          final y = margin + 1300000 + r * 520000;
          if (r == 0) {
            buffer.write(_solidRect(spId++, 'D97757', margin, y, cxW - margin*2, 480000));
          }
          for (var c = 0; c < rows[r].length; c++) {
            buffer.write(_textBox(
              spId++,
              rows[r][c],
              margin + c * colW + 80000,
              y + 40000,
              colW - 120000,
              440000,
              fontSize: 2000,
              bold: r == 0,
              color: r == 0 ? "FFFFFF" : "F2F0EA",
            ));
          }
        }
      }
      break;

    case 'team':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final members = slide.steps.isNotEmpty
          ? slide.steps.take(4).toList()
          : slide.points.take(4).map((p) {
              final idx = p.indexOf(':');
              return {
                'label': idx > 0 ? p.substring(0, idx).trim() : p.trim(),
                'sub': idx > 0 ? p.substring(idx + 1).trim() : '',
              };
            }).toList();
      if (members.isNotEmpty) {
        final colW = (cxW - margin * (members.length + 1)) ~/ members.length;
        for (var i = 0; i < members.length; i++) {
          final x = margin + i * (colW + margin);
          buffer.write(_solidRect(spId++, '3A3A46', x, margin + 1600000, colW, 2600000));
          buffer.write(_textBox(spId++, members[i]['label'] ?? '', x + 150000, margin + 2400000, colW - 300000, 600000, fontSize: 2600, align: "ctr", bold: true));
          buffer.write(_textBox(spId++, members[i]['sub'] ?? '', x + 150000, margin + 3100000, colW - 300000, 900000, fontSize: 2000, align: "ctr", color: "B8B2A6"));
        }
      }
      break;

    case 'pricing':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final planCols = slide.columns.isNotEmpty
          ? slide.columns
          : slide.points.map((p) => [p]).toList();
      final headings = slide.columnsHeading.isNotEmpty
          ? slide.columnsHeading
          : const ['Basic', 'Pro', 'Enterprise'];
      final planCount = headings.length.clamp(1, 3);
      if (planCols.isNotEmpty) {
        final colW = (cxW - margin * (planCount + 1)) ~/ planCount;
        for (var i = 0; i < planCount; i++) {
          final x = margin + i * (colW + margin);
          buffer.write(_textBox(spId++, headings[i], x, margin + 1400000, colW, 700000, fontSize: 3200, align: "ctr", bold: true, color: i == 1 ? "D97757" : "F2F0EA"));
          if (i < planCols.length) {
            buffer.write(_bulletList(spId++, planCols[i].take(6).toList(), x, margin + 2300000, colW, cyH - margin*2 - 2300000, fontSize: 2200));
          }
        }
      }
      break;

    case 'faq':
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      final faqs = slide.steps.isNotEmpty
          ? slide.steps.take(4).toList()
          : slide.points.take(4).map((p) {
              final idx = p.indexOf('?');
              return {
                'label': idx >= 0 ? p.substring(0, idx + 1).trim() : p.trim(),
                'sub': idx >= 0 ? p.substring(idx + 1).trim() : '',
              };
            }).toList();
      var fy = margin + 1400000;
      for (final f in faqs) {
        buffer.write(_textBox(spId++, f['label'] ?? '', margin, fy, cxW - margin*2, 550000, fontSize: 2600, bold: true));
        final ans = f['sub'] ?? '';
        if (ans.isNotEmpty) {
          buffer.write(_textBox(spId++, ans, margin, fy + 550000, cxW - margin*2, 650000, fontSize: 2200, color: "B8B2A6"));
        }
        fy += 1350000;
      }
      break;

    case 'showcase':
      if (imageId != null) {
        buffer.write(_imageRect(spId++, 2, margin, margin, cxW - margin*2, 2600000));
      } else if (slide.imagePrompt.isNotEmpty) {
        buffer.write(_textBox(spId++, "Image: ${slide.imagePrompt}", margin, margin, cxW - margin*2, 2600000, fontSize: 2200, align: "ctr", color: "8E8B85"));
      }
      buffer.write(_textBox(spId++, slide.title, margin, margin + 2900000, cxW - margin*2, 900000, fontSize: 4400, bold: true, color: "D97757"));
      buffer.write(_bulletList(spId++, slide.points.take(4).toList(), margin, margin + 4000000, cxW - margin*2, cyH - margin*2 - 4200000, fontSize: 2600));
      break;

    default:
      // Fallback
      buffer.write(_textBox(spId++, slide.title, margin, margin, cxW - margin*2, 1000000, fontSize: 4400, bold: true, color: "D97757"));
      buffer.write(_bulletList(spId++, slide.points, margin, margin + 1200000, cxW - margin*2, cyH - margin*2 - 1200000, fontSize: 2800));
  }

  // Decorative shape widgets (picker-inserted) as native autoshapes.
  final shapes =
      slide.widgets.where((w) => w['type'] == 'shape').toList();
  for (var i = 0; i < shapes.length; i++) {
    final w = shapes[i];
    final kind = (w['kind'] ?? 'rect').toString();
    final geom = switch (kind) {
      'circle' => 'ellipse',
      'triangle' => 'triangle',
      'diamond' => 'diamond',
      'star' => 'star5',
      'arrow' => 'rightArrow',
      'hexagon' => 'hexagon',
      _ => 'rect',
    };
    final hex = (w['color'] ?? '#d97757')
        .toString()
        .replaceAll('#', '')
        .toUpperCase();
    final x = margin + i * 520000;
    final y = cyH - 980000;
    buffer.write('''
      <p:sp><p:nvSpPr><p:cNvPr id="${spId++}" name="Shape $kind"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="360000" cy="360000"/></a:xfrm><a:prstGeom prst="$geom"><a:avLst/></a:prstGeom><a:solidFill><a:srgbClr val="$hex"/></a:solidFill></p:spPr></p:sp>''');
  }

  buffer.write('''
    </p:spTree>
  </p:cSld>
</p:sld>''');
  return _utf8(buffer.toString());
}

/// Import: parse a .pptx byte buffer into slides (text + speaker notes).
/// Layout is heuristic (title-only -> title, else bullets) so any deck —
/// ours or PowerPoint's — becomes an editable starting point for Restyle /
/// regen. Images are skipped on purpose (binary blobs don't survive the
/// text model round-trip). Never throws: garbage yields an empty list.
List<Slide> parsePptx(List<int> bytes) {
  final out = <Slide>[];
  try {
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      return out; // not a zip
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final slideFiles =
        archive.files
            .where((f) =>
                RegExp(r'^ppt/slides/slide(\d+)\.xml$').hasMatch(f.name))
            .toList()
          ..sort((a, b) =>
              _pptxSlideNumber(a.name).compareTo(_pptxSlideNumber(b.name)));
    if (slideFiles.isEmpty) return out;
    for (final f in slideFiles) {
      final xmlStr =
          utf8.decode(f.content as List<int>, allowMalformed: true);
      final texts = _pptxTexts(xmlStr)
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();
      if (texts.isEmpty) continue;
      out.add(Slide(
        title: texts.first,
        points: texts.skip(1).toList(),
        layout: texts.length <= 1 ? 'title' : 'bullets',
        speakerNotes: _pptxNotes(archive, _pptxSlideNumber(f.name)),
      ));
    }
  } catch (_) {}
  return out;
}

int _pptxSlideNumber(String name) {
  final m = RegExp(r'slide(\d+)\.xml$').firstMatch(name);
  return int.tryParse(m?.group(1) ?? '') ?? 0;
}

/// All <a:t> runs in document order (namespace-agnostic).
List<String> _pptxTexts(String xmlStr) {
  return RegExp(r'<a:t>([^<]*)</a:t>')
      .allMatches(xmlStr)
      .map((m) => _unescapeXml(m.group(1) ?? ''))
      .toList();
}

