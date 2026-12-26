part of '../../text_processing_toolkit_service.dart';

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

List<double> _pdfSheetSize(String id, String orientation) {
  final base = _pdfPaperSizes[id.toLowerCase()] ?? _pdfPaperSizes['a4']!;
  if (orientation.toLowerCase() == 'portrait') return base;
  return [base[1], base[0]];
}

// ── PDF preflight ────────────────────────────────────────────────────────
