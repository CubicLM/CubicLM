part of '../../text_processing_toolkit_service.dart';

/// PDF Preflight — tool implementation (pdf-preflight).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsPdfPreflight() => [
        _file('file', 'PDF file'),
      ];
