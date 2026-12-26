part of '../../text_processing_toolkit_service.dart';

/// Matte Generator — tool implementation (matte-generator).

TptResult _mediaMatte(Map<String, dynamic> v) {
  final file = _requireFile(v, 'image', label: 'image');
  final matteType = _s(v, 'matteType', 'blur');
  final matteColor = _parseColor(_s(v, 'matteColor', '#ffffff'));
  final outputSize = _i(v, 'outputSize', 1080).clamp(64, 4096);
  final customRatio = _b(v, 'customRatio');
  final ratioW = _i(v, 'ratioW', 1).clamp(1, 20);
  final ratioH = _i(v, 'ratioH', 1).clamp(1, 20);
  final paddingPct = _d(v, 'padding', 8).clamp(0, 45);
  final src = _mediaDecode(file, 'image');
  int outW, outH;
  if (customRatio) {
    outW = outputSize;
    outH = (outputSize * ratioH / ratioW).round().clamp(16, 8192);
  } else {
    outW = outputSize;
    outH = outputSize;
  }
  final canvas = img.Image(width: outW, height: outH, numChannels: 4);
  if (matteType == 'blur') {
    final blurred = img.copyResize(src, width: 24, height: 24);
    final scaled = img.copyResize(blurred, width: outW, height: outH);
    img.compositeImage(canvas, scaled, dstX: 0, dstY: 0);
  } else if (matteType == 'gradient') {
    for (var y = 0; y < outH; y++) {
      final t = y / outH;
      final c = _Rgb(
        (matteColor.r * (1 - t) + 255 * t).round(),
        (matteColor.g * (1 - t) + 255 * t).round(),
        (matteColor.b * (1 - t) + 255 * t).round(),
      );
      for (var x = 0; x < outW; x++) {
        canvas.setPixelRgba(x, y, c.r, c.g, c.b, 255);
      }
    }
  } else {
    img.fill(canvas, color: matteColor.imgColor);
  }
  final padX = (outW * paddingPct / 100).round();
  final padY = (outH * paddingPct / 100).round();
  final availW = math.max(1, outW - padX * 2);
  final availH = math.max(1, outH - padY * 2);
  final scale = math.min(availW / src.width, availH / src.height);
  final resized = img.copyResize(
    src,
    width: (src.width * scale).round().clamp(1, outW),
    height: (src.height * scale).round().clamp(1, outH),
  );
  final dstX = ((outW - resized.width) / 2).round();
  final dstY = ((outH - resized.height) / 2).round();
  img.compositeImage(canvas, resized, dstX: dstX, dstY: dstY);
  return _mediaImageResult(
    'Matte ($matteType) generated: ${canvas.width}×${canvas.height} with ${paddingPct.toStringAsFixed(0)}% padding.',
    'Matte-style $matteType background applied.',
    canvas,
    'png',
    name: 'matte.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsMatteGenerator() => [
        _file('image', 'Image', imageOnly: true),
        _choice('matteType', 'Matte style', 'blur|solid|gradient', def: 'blur'),
        _col('matteColor', 'Matte color', def: '#ffffff'),
        _num('outputSize', 'Output width (px)', def: 1080, min: 64, max: 4096),
        _bool('customRatio', 'Use custom aspect ratio'),
        _num('ratioW', 'Ratio width', def: 1, min: 1, max: 20),
        _num('ratioH', 'Ratio height', def: 1, min: 1, max: 20),
        _num('padding', 'Padding (%)', def: 8, min: 0, max: 45),
      ];
