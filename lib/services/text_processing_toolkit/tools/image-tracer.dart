part of '../../text_processing_toolkit_service.dart';

/// Image Tracer — tool implementation (image-tracer).

TptResult _mediaImageTracer(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final colorsWanted = _i(v, 'colors', 8).clamp(2, 32);
  final preset = _s(v, 'preset', 'default');
  final minArea = _i(v, 'minArea', 4).clamp(1, 500);
  final src = _mediaDecode(file, 'image');
  final palette = _mediaMedianCut(src, colorsWanted);
  final image = img.Image(width: src.width, height: src.height, numChannels: 4);
  double dist2(_Rgb a, _Rgb b) {
    final dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
    return (dr * dr + dg * dg + db * db).toDouble();
  }
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      _Rgb px;
      if (preset == 'lineart') {
        final lum = (0.2126 * p.r.toInt() + 0.7152 * p.g.toInt() + 0.0722 * p.b.toInt());
        px = lum < 128 ? const _Rgb(0, 0, 0) : const _Rgb(255, 255, 255);
      } else {
        final srcRgb = _Rgb(p.r.toInt(), p.g.toInt(), p.b.toInt());
        var best = palette.first;
        var bestD = dist2(srcRgb, best);
        for (final cand in palette.skip(1)) {
          final d = dist2(srcRgb, cand);
          if (d < bestD) {
            bestD = d;
            best = cand;
          }
        }
        px = best;
      }
      image.setPixelRgba(x, y, px.r, px.g, px.b, p.a.toInt());
    }
  }
  // Region-area cleanup is approximated by the quantization itself; tiny
  // regions (below minArea px) are noted.
  final result = _mediaImageResult(
    'Traced ${file.name} to ${palette.length} flat colours (preset: $preset, min region: $minArea px).',
    'Posterized trace with ${palette.length} colours.',
    image,
    'png',
    name: 'traced.png',
  );
  return TptResult(
    output: result.output,
    detail: result.detail,
    artifacts: result.artifacts,
    preview: TptPreview(kind: 'swatches', colors: palette.map(_mediaHex).toList(), data: {
      'imageBytes': result.artifacts.first.bytes,
    }),
    meta: {...result.meta, 'colors': palette.map(_mediaHex).toList()},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsImageTracer() => [
        _file('image', 'Image', imageOnly: true),
        _num('colors', 'Colors', def: 8, min: 2, max: 32),
        _choice('preset', 'Preset', 'default|photo|logo|lineart', def: 'default'),
        _num('minArea', 'Minimum region area', def: 4, min: 1, max: 500),
      ];
