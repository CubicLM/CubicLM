part of '../../text_processing_toolkit_service.dart';

/// Image Clipper — tool implementation (image-clipper).

TptResult _mediaImageClipper(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'PNG image');
  final alphaThreshold = _i(v, 'alphaThreshold', 0).clamp(0, 255);
  final expandPx = _i(v, 'expandPx', 0).clamp(0, 200);
  final fillBgFlag = _b(v, 'fillBg');
  final bg = _parseColor(_s(v, 'bgColor', '#ffffff'));
  final outputFormat = _s(v, 'outputFormat', 'png');
  final jpegQuality = _i(v, 'jpegQuality', 92).clamp(1, 100);
  final minSize = _i(v, 'minSize', 0).clamp(0, 4096);
  final src = _mediaDecode(file, 'image');
  var minX = src.width, minY = src.height, maxX = -1, maxY = -1;
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      if (src.getPixel(x, y).a > alphaThreshold) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < 0) throw ArgumentError('Image is fully transparent at the given alpha threshold.');
  minX = math.max(0, minX - expandPx);
  minY = math.max(0, minY - expandPx);
  maxX = math.min(src.width - 1, maxX + expandPx);
  maxY = math.min(src.height - 1, maxY + expandPx);
  var clipped = img.copyCrop(src,
      x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
  if (fillBgFlag) clipped = _mediaFlatten(clipped, bg);
  img.Image finalImage = clipped;
  if (minSize > 0 && (clipped.width < minSize || clipped.height < minSize)) {
    final scale = math.max(minSize / clipped.width, minSize / clipped.height);
    finalImage = img.copyResize(clipped,
        width: (clipped.width * scale).round(), height: (clipped.height * scale).round());
  }
  return _mediaImageResult(
    'Clipped to content bounds: ${finalImage.width}×${finalImage.height} (was ${src.width}×${src.height}).',
    'Auto-clipped transparent borders.',
    finalImage,
    outputFormat,
    quality: jpegQuality,
    name: 'clipped.${_mediaExt(outputFormat)}',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsImageClipper() => [
        _file('image', 'PNG image', imageOnly: true),
        _num('alphaThreshold', 'Alpha threshold', def: 0, min: 0, max: 255),
        _num('expandPx', 'Expand bounds (px)', def: 0, min: 0, max: 200),
        _bool('fillBg', 'Fill background'),
        _col('bgColor', 'Background color', def: '#ffffff'),
        _choice('outputFormat', 'Output format', 'png|jpeg|webp', def: 'png'),
        _num('jpegQuality', 'JPEG quality', def: 92, min: 1, max: 100),
        _num('minSize', 'Minimum size (px)', def: 0, min: 0, max: 4096),
      ];
