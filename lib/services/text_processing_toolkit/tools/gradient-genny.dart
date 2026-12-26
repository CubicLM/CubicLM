part of '../../text_processing_toolkit_service.dart';

/// Gradient Generator — tool implementation (gradient-genny).

TptResult _mediaGradient(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'linear');
  final angleDeg = _d(v, 'angle', 90);
  final colorInputs = _s(v, 'colors', '#ff7e5f, #feb47b, #6a11cb');
  final w = _i(v, 'width', 800).clamp(64, 2048);
  final h = _i(v, 'height', 600).clamp(64, 2048);
  final stops = colorInputs
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map(_parseColor)
      .toList();
  if (stops.length < 2) throw ArgumentError('Provide at least two comma-separated colors.');
  _Rgb sample(double t) {
    t = t.clamp(0, 1).toDouble();
    final pos = t * (stops.length - 1);
    final i = pos.floor().clamp(0, stops.length - 2);
    final f = pos - i;
    final a = stops[i], b = stops[i + 1];
    return _Rgb(
      (a.r + (b.r - a.r) * f).round(),
      (a.g + (b.g - a.g) * f).round(),
      (a.b + (b.b - a.b) * f).round(),
    );
  }
  final image = img.Image(width: w, height: h, numChannels: 4);
  final angle = angleDeg * math.pi / 180;
  final cosA = math.cos(angle), sinA = math.sin(angle);
  final diag = math.sqrt(w * w + h * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      double t;
      switch (mode) {
        case 'radial':
          final dx = x - w / 2, dy = y - h / 2;
          t = math.sqrt(dx * dx + dy * dy) / (diag / 2);
          break;
        case 'conic':
          final dx = x - w / 2, dy = y - h / 2;
          var a = math.atan2(dy, dx) - angle;
          if (a < 0) a += 2 * math.pi;
          t = a / (2 * math.pi);
          break;
        case 'corner':
          final dx = x.toDouble(), dy = y.toDouble();
          t = math.sqrt(dx * dx + dy * dy) / diag;
          break;
        case 'linear':
        default:
          t = (((x - w / 2) * cosA + (y - h / 2) * sinA) / diag) + 0.5;
      }
      final c = sample(t);
      image.setPixelRgba(x, y, c.r, c.g, c.b, 255);
    }
  }
  final css = switch (mode) {
    'radial' => 'radial-gradient(circle, ${stops.map(_mediaHex).join(', ')})',
    'conic' => 'conic-gradient(from ${angleDeg}deg, ${stops.map(_mediaHex).join(', ')})',
    'corner' => 'radial-gradient(at top left, ${stops.map(_mediaHex).join(', ')})',
    _ => 'linear-gradient(${angleDeg}deg, ${stops.map(_mediaHex).join(', ')})',
  };
  final result = _mediaImageResult(
    'Gradient ($mode, ${angleDeg}deg): ${stops.map(_mediaHex).join(', ')}\nCSS: $css',
    '$mode gradient rendered ($w×$h).',
    image,
    'png',
    name: 'gradient.png',
  );
  return TptResult(
    output: result.output,
    detail: result.detail,
    artifacts: result.artifacts,
    preview: TptPreview(kind: 'gradient', colors: stops.map(_mediaHex).toList(), data: {
      'mode': mode,
      'angle': angleDeg,
      'css': css,
    }),
    meta: result.meta,
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsGradientGenny() => [
        _choice('mode', 'Gradient mode', 'linear|radial|conic|corner', def: 'linear'),
        _num('angle', 'Angle (degrees)', def: 90, min: 0, max: 360),
        _txt('colors', 'Colors (comma separated)',
            def: '#ff7e5f, #feb47b, #6a11cb'),
        _num('width', 'Width', def: 800, min: 64, max: 2048),
        _num('height', 'Height', def: 600, min: 64, max: 2048),
      ];
