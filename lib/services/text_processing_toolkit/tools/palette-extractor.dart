part of '../../text_processing_toolkit_service.dart';

/// Palette Extractor — tool implementation (palette-extractor).

TptResult _mediaPaletteExtractor(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final count = _i(v, 'count', 5).clamp(2, 10);
  final strategy = _s(v, 'strategy', 'dominant');
  final image = _mediaDecode(file, 'image');
  var colors = _mediaMedianCut(image, count);
  switch (strategy) {
    case 'vibrant':
      colors.sort((a, b) => _rgbToHsv(b)[1].compareTo(_rgbToHsv(a)[1]));
      break;
    case 'muted':
      colors.sort((a, b) => _rgbToHsv(a)[1].compareTo(_rgbToHsv(b)[1]));
      break;
    case 'pastel':
      colors = colors.map((c) {
        final hsl = _rgbToHsl(c);
        return _hslToRgb(hsl[0], math.min(hsl[1], 0.45), math.max(hsl[2], 0.72));
      }).toList();
      break;
    case 'dark':
      colors.sort((a, b) => a.luminance.compareTo(b.luminance));
      break;
    case 'light':
      colors.sort((a, b) => b.luminance.compareTo(a.luminance));
      break;
    case 'colorful':
      colors.sort((a, b) {
        final sa = _rgbToHsv(a)[1], sb2 = _rgbToHsv(b)[1];
        return sb2.compareTo(sa);
      });
      break;
    case 'balanced':
    default:
      break;
  }
  final text = _mediaPaletteText(colors);
  return _mediaSwatches(
    'EXTRACTED PALETTE ($strategy)\n${'─' * 56}\n$text',
    'Extracted ${colors.length} colors ($strategy) from ${file.name}.',
    colors,
    artifactText: text,
    artifactName: 'palette.txt',
  );
}

// ── Colour blindness simulation ──────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsPaletteExtractor() => [
        _file('image', 'Image', imageOnly: true),
        _num('count', 'Colors', def: 5, min: 2, max: 10),
        _choice('strategy', 'Strategy',
            'dominant|vibrant|muted|pastel|dark|light|colorful|balanced',
            def: 'dominant'),
      ];
