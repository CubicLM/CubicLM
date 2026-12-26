part of '../../text_processing_toolkit_service.dart';

/// Placeholder Generator — tool implementation (placeholder-genny).

TptResult _mediaPlaceholderGenny(Map<String, dynamic> v) {
  final w = _i(v, 'width', 800).clamp(16, 4000);
  final h = _i(v, 'height', 600).clamp(16, 4000);
  final bg = _parseColor(_s(v, 'bgColor', '#e2e2e2'));
  final fg = _parseColor(_s(v, 'textColor', '#666666'));
  final text = _s(v, 'text').trim();
  final format = _s(v, 'format', 'png');
  final display = text.isEmpty ? '$w × $h' : text;
  if (format == 'svg') {
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">'
        '<rect width="100%" height="100%" fill="${bg.hex()}"/>'
        '<text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle"'
        ' font-family="sans-serif" font-size="24" fill="${fg.hex()}">${_htmlEscape(display)}</text></svg>';
    return TptResult(
      output: svg,
      detail: 'SVG placeholder $w×$h generated.',
      artifacts: [TptArtifact(name: 'placeholder.svg', bytes: _textBytes(svg), mime: 'image/svg+xml')],
      meta: {'width': w, 'height': h},
    );
  }
  final image = _mediaPlaceholderRaster(w, h, bg, fg, display, 24);
  return _mediaImageResult(
      'Placeholder $w×$h generated.', 'Placeholder image generated ($w×$h).', image, 'png',
      name: 'placeholder.png');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPlaceholderGenny() => [
        _num('width', 'Width', def: 800, min: 16, max: 4000),
        _num('height', 'Height', def: 600, min: 16, max: 4000),
        _col('bgColor', 'Background', def: '#e2e2e2'),
        _col('textColor', 'Text color', def: '#666666'),
        _txt('text', 'Custom text (optional)'),
        _choice('format', 'Format', 'png|svg', def: 'png'),
      ];
