part of '../../text_processing_toolkit_service.dart';

/// Watermarker — tool implementation (watermarker).

TptResult _mediaWatermarker(Map<String, dynamic> v) {
  final baseFile = _requireFile(v, 'baseImage', label: 'base image');
  final markFile = _requireFile(v, 'watermark', label: 'watermark image');
  final position = _s(v, 'position', 'br');
  final opacity = _d(v, 'opacity', 55).clamp(0, 100) / 100;
  final scalePct = _d(v, 'scale', 20).clamp(1, 100);
  final paddingPct = _d(v, 'padding', 4).clamp(0, 30);
  final blendMode = _s(v, 'blendMode', 'normal');
  final base = _mediaDecode(baseFile, 'base image');
  var mark = _mediaDecode(markFile, 'watermark image');
  final targetW = (base.width * scalePct / 100).round().clamp(1, base.width);
  final targetH = (mark.height * targetW / mark.width).round().clamp(1, base.height);
  mark = img.copyResize(mark, width: targetW, height: targetH);
  final padX = (base.width * paddingPct / 100).round();
  final padY = (base.height * paddingPct / 100).round();
  int dx, dy;
  switch (position) {
    case 'bl':
      dx = padX;
      dy = base.height - mark.height - padY;
      break;
    case 'tr':
      dx = base.width - mark.width - padX;
      dy = padY;
      break;
    case 'tl':
      dx = padX;
      dy = padY;
      break;
    case 'mc':
      dx = (base.width - mark.width) ~/ 2;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'mr':
      dx = base.width - mark.width - padX;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'ml':
      dx = padX;
      dy = (base.height - mark.height) ~/ 2;
      break;
    case 'tc':
      dx = (base.width - mark.width) ~/ 2;
      dy = padY;
      break;
    case 'bc':
      dx = (base.width - mark.width) ~/ 2;
      dy = base.height - mark.height - padY;
      break;
    case 'random':
      dx = (base.width - mark.width) * _secureRandom.nextDouble().round().clamp(0, 1);
      dy = (base.height - mark.height) * _secureRandom.nextDouble().round().clamp(0, 1);
      if (dx < 0) dx = padX;
      if (dy < 0) dy = padY;
      break;
    case 'br':
    default:
      dx = base.width - mark.width - padX;
      dy = base.height - mark.height - padY;
  }
  final out = img.Image.from(base);
  // Manual per-pixel blend so opacity + blend mode apply.
  final resizedMark = mark;
  for (var my = 0; my < resizedMark.height; my++) {
    for (var mx = 0; mx < resizedMark.width; mx++) {
      final bx = dx + mx, by = dy + my;
      if (bx < 0 || by < 0 || bx >= out.width || by >= out.height) continue;
      final mp = resizedMark.getPixel(mx, my);
      final bp = out.getPixel(bx, by);
      final alpha = (mp.a.toInt() / 255) * opacity;
      if (alpha <= 0) continue;
      int blendCh(int b, int o) {
        final blended = _mediaBlendChannel(blendMode, b.toDouble(), o.toDouble());
        return (b * (1 - alpha) + blended * alpha).round().clamp(0, 255);
      }
      out.setPixelRgba(
        bx,
        by,
        blendCh(bp.r.toInt(), mp.r.toInt()),
        blendCh(bp.g.toInt(), mp.g.toInt()),
        blendCh(bp.b.toInt(), mp.b.toInt()),
        bp.a.toInt(),
      );
    }
  }
  return _mediaImageResult(
    'Watermark ($position, $blendMode, ${(opacity * 100).toStringAsFixed(0)}% opacity) applied.',
    'Watermark applied at $position.',
    out,
    'png',
    name: 'watermarked.png',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsWatermarker() => [
        _file('baseImage', 'Base image', imageOnly: true),
        _file('watermark', 'Watermark image (PNG)', imageOnly: true),
        _choice('position', 'Position',
            'br|bl|tr|tl|mc|mr|ml|tc|bc|random', def: 'br'),
        _num('opacity', 'Opacity (%)', def: 55, min: 0, max: 100),
        _num('scale', 'Watermark width (%)', def: 20, min: 1, max: 100),
        _num('padding', 'Padding (%)', def: 4, min: 0, max: 30),
        _choice('blendMode', 'Blend mode', 'normal|multiply|screen|overlay', def: 'normal'),
      ];
