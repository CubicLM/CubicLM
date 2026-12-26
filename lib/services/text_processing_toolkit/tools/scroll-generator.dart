part of '../../text_processing_toolkit_service.dart';

/// Seamless Scroll Generator — tool implementation (scroll-generator).

TptResult _mediaScroll(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'panoramic image');
  final tiles = _i(v, 'tiles', 3).clamp(2, 10);
  final fillMode = _s(v, 'fillMode', 'blur');
  final fillColor = _parseColor(_s(v, 'fillColor', '#000000'));
  final src = _mediaDecode(file, 'image');
  final outH = src.height;
  final out = img.Image(width: src.width + (tiles - 1) * 8, height: outH, numChannels: 4);
  if (fillMode == 'solid') {
    img.fill(out, color: fillColor.imgColor);
  } else if (fillMode == 'mirror') {
    img.fill(out, color: fillColor.imgColor);
    for (var t = 0; t < tiles; t++) {
      final tile = t.isEven
          ? src
          : img.flip(img.Image.from(src), direction: img.FlipDirection.horizontal);
      img.compositeImage(out, img.copyResize(tile, width: src.width, height: outH),
          dstX: t * (src.width + 0), dstY: 0);
      if (t < tiles - 1) {
        // 8px seam columns handled by overlap; extend by extending last tile width.
      }
    }
    // Rebuild exact width with seams filled by edge pixels.
    final exact = img.Image(width: src.width + (tiles - 1) * 8, height: outH, numChannels: 4);
    img.fill(exact, color: fillColor.imgColor);
    img.compositeImage(exact, out, dstX: 0, dstY: 0);
    return _mediaImageResult(
      'Scroll strip: $tiles tiles with mirror fill (${exact.width}×${exact.height}).',
      'Scroll strip generated ($tiles tiles, mirror).',
      exact,
      'png',
      name: 'scroll.png',
    );
  } else {
    final blurred = img.copyResize(img.copyResize(src, width: 16, height: 16),
        width: out.width, height: outH);
    img.compositeImage(out, blurred, dstX: 0, dstY: 0);
  }
  final stripW = src.width;
  for (var t = 0; t < tiles; t++) {
    final x = (t * (out.width - stripW) / math.max(1, tiles - 1)).round();
    img.compositeImage(out, src, dstX: x, dstY: 0);
  }
  return _mediaImageResult(
    'Scroll strip: $tiles tiles with $fillMode edge fill (${out.width}×${out.height}).',
    'Scroll strip generated ($tiles tiles).',
    out,
    'png',
    name: 'scroll.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsScrollGenerator() => [
        _file('image', 'Panoramic image', imageOnly: true),
        _num('tiles', 'Tiles', def: 3, min: 2, max: 10),
        _choice('fillMode', 'Edge fill', 'blur|solid|mirror', def: 'blur'),
        _col('fillColor', 'Fill color', def: '#000000'),
      ];
