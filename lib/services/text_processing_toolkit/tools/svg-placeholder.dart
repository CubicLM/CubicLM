part of '../../text_processing_toolkit_service.dart';

/// SVG Placeholder — tool implementation (svg-placeholder).

TptResult _mediaSvgPlaceholder(Map<String, dynamic> v) {
  final w = _i(v, 'width', 600).clamp(16, 4000);
  final h = _i(v, 'height', 350).clamp(16, 4000);
  final fontSize = _d(v, 'fontSize', 26);
  final bg = _parseColor(_s(v, 'bgColor', '#cccccc'));
  final fg = _parseColor(_s(v, 'fgColor', '#333333'));
  final radius = _d(v, 'borderRadius', 8).clamp(0, 200);
  final text = _s(v, 'customText', '$w × $h');
  final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">'
      '<rect width="100%" height="100%" rx="${_formatNum(radius)}" fill="${bg.hex()}"/>'
      '<text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle"'
      ' font-family="sans-serif" font-size="${_formatNum(fontSize)}" fill="${fg.hex()}">${_htmlEscape(text.trim().isEmpty ? '$w × $h' : text)}</text></svg>';
  return TptResult(
    output: svg,
    detail: 'SVG placeholder $w×$h generated.',
    artifacts: [TptArtifact(name: 'placeholder.svg', bytes: _textBytes(svg), mime: 'image/svg+xml')],
  );
}

// ── Palettes ─────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsSvgPlaceholder() => [
        _num('width', 'Width', def: 600, min: 16, max: 4000),
        _num('height', 'Height', def: 350, min: 16, max: 4000),
        _num('fontSize', 'Font size', def: 26, min: 8, max: 200),
        _col('bgColor', 'Background', def: '#cccccc'),
        _col('fgColor', 'Foreground', def: '#333333'),
        _num('borderRadius', 'Border radius', def: 8, min: 0, max: 200),
        _txt('customText', 'Custom text', def: '600 × 350'),
      ];
