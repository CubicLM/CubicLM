part of '../../text_processing_toolkit_service.dart';

/// Artwork Enhancer — tool implementation (artwork-enhancer).

TptResult _mediaArtworkEnhancer(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'artwork image');
  final opacityPct = _d(v, 'opacity', 2).clamp(0, 100);
  final noiseScale = _i(v, 'noiseScale', 1).clamp(1, 8);
  final noiseType = _s(v, 'noiseType', 'colour');
  final blendMode = _s(v, 'blendMode', 'overlay');
  final seed = _i(v, 'seed', 1);
  final src = _mediaDecode(file, 'image');
  final rnd = math.Random(seed == 0 ? 1 : seed);
  final image = img.Image.from(src);
  final amount = opacityPct / 100;
  int blendVal(int base, int noise) {
    switch (blendMode) {
      case 'add':
        return (base + noise * amount).round().clamp(0, 255);
      case 'normal':
        return (base * (1 - amount) + noise * amount).round().clamp(0, 255);
      case 'overlay':
      default:
        final blended = _mediaBlendChannel('overlay', base.toDouble(), noise.toDouble());
        return (base * (1 - amount) + blended * amount).round().clamp(0, 255);
    }
  }
  for (var by = 0; by < src.height; by += noiseScale) {
    for (var bx = 0; bx < src.width; bx += noiseScale) {
      final nr = rnd.nextInt(256);
      final ng = noiseType == 'mono' ? nr : rnd.nextInt(256);
      final nb = noiseType == 'mono' ? nr : rnd.nextInt(256);
      for (var y = by; y < math.min(by + noiseScale, src.height); y++) {
        for (var x = bx; x < math.min(bx + noiseScale, src.width); x++) {
          final p = src.getPixel(x, y);
          image.setPixelRgba(
            x,
            y,
            blendVal(p.r.toInt(), nr),
            blendVal(p.g.toInt(), ng),
            blendVal(p.b.toInt(), nb),
            p.a.toInt(),
          );
        }
      }
    }
  }
  return _mediaImageResult(
    'Artwork enhanced: $noiseType grain at ${opacityPct.toStringAsFixed(0)}% opacity ($blendMode blend, scale $noiseScale, seed $seed).',
    'Film grain applied for texture.',
    image,
    'png',
    name: 'enhanced.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsArtworkEnhancer() => [
        _file('image', 'Artwork image', imageOnly: true),
        _num('opacity', 'Noise opacity (%)', def: 2, min: 0, max: 100),
        _num('noiseScale', 'Noise scale', def: 1, min: 1, max: 8),
        _choice('noiseType', 'Noise type', 'colour|mono', def: 'colour'),
        _choice('blendMode', 'Noise placement', 'overlay|normal|add', def: 'overlay'),
        _num('seed', 'Seed', def: 1),
      ];
