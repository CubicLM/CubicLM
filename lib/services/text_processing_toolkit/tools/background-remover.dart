part of '../../text_processing_toolkit_service.dart';

/// Background Remover — tool implementation (background-remover).

TptResult _mediaBackgroundRemover(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final tolerance = _d(v, 'tolerance', 38).clamp(1, 160);
  final soft = _b(v, 'softEdges', true);
  final src = _mediaDecode(file, 'image');
  // Background estimate from the four corners.
  int sr = 0, sg = 0, sbv = 0, n = 0;
  for (final pos in [
    [0, 0],
    [src.width - 1, 0],
    [0, src.height - 1],
    [src.width - 1, src.height - 1],
  ]) {
    final p = src.getPixel(pos[0], pos[1]);
    sr += p.r.toInt();
    sg += p.g.toInt();
    sbv += p.b.toInt();
    n++;
  }
  final bgR = sr / n, bgG = sg / n, bgB = sbv / n;
  final image = img.Image(width: src.width, height: src.height, numChannels: 4);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final dr = p.r.toInt() - bgR, dg = p.g.toInt() - bgG, db = p.b.toInt() - bgB;
      final dist = math.sqrt(dr * dr + dg * dg + db * db);
      int alpha;
      if (dist <= tolerance) {
        alpha = soft ? (dist / tolerance * 255).round().clamp(0, 255) : 0;
        if (!soft) alpha = 0;
      } else {
        alpha = p.a.toInt();
      }
      image.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), alpha);
    }
  }
  return _mediaImageResult(
    'Background removed from ${file.name} (tolerance ${tolerance.toStringAsFixed(0)}${soft ? ', feathered edges' : ''}). Output has transparency.',
    'Background removed (${tolerance.toStringAsFixed(0)} tolerance).',
    image,
    'png',
    name: 'no-background.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsBackgroundRemover() => [
        _file('image', 'Image', imageOnly: true),
        _num('tolerance', 'Background tolerance', def: 38, min: 1, max: 160),
        _bool('softEdges', 'Feather edges', def: true),
      ];
