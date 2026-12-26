part of '../../text_processing_toolkit_service.dart';

/// Colour Blindness Simulator — tool implementation (colour-blindness-sim).

List<double> _mediaCvdMatrix(String type) => switch (type) {
      'protanopia' => [0.567, 0.433, 0, 0.558, 0.442, 0, 0, 0.242, 0.758],
      'tritanopia' => [0.95, 0.05, 0, 0, 0.433, 0.567, 0, 0.475, 0.525],
      'achromatopsia' => [0.299, 0.587, 0.114, 0.299, 0.587, 0.114, 0.299, 0.587, 0.114],
      _ => [0.625, 0.375, 0, 0.7, 0.3, 0, 0, 0.3, 0.7], // deuteranopia
    };

_Rgb _mediaSimulateOne(_Rgb c, String type) {
  final m = _mediaCvdMatrix(type);
  int ch(double v) => (v * 255).round().clamp(0, 255);
  return _Rgb(
    ch(_unlin(m[0] * _lin(c.r / 255) + m[1] * _lin(c.g / 255) + m[2] * _lin(c.b / 255))),
    ch(_unlin(m[3] * _lin(c.r / 255) + m[4] * _lin(c.g / 255) + m[5] * _lin(c.b / 255))),
    ch(_unlin(m[6] * _lin(c.r / 255) + m[7] * _lin(c.g / 255) + m[8] * _lin(c.b / 255))),
  );
}

TptResult _mediaColourBlindness(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'color');
  final type = _s(v, 'type', 'deuteranopia');
  if (mode == 'image') {
    final file = _requireFile(v, 'image', label: 'image');
    final src = _mediaDecode(file, 'image');
    final image = img.Image(width: src.width, height: src.height, numChannels: 4);
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final sim = _mediaSimulateOne(_Rgb(p.r.toInt(), p.g.toInt(), p.b.toInt(), p.a.toInt() / 255), type);
        image.setPixelRgba(x, y, sim.r, sim.g, sim.b, p.a.toInt());
      }
    }
    return _mediaImageResult(
      'Colour-vision simulation ($type) applied to ${file.name}.',
      'Simulated $type vision for the image.',
      image,
      'png',
      name: 'colourblind.png',
    );
  }
  final base = _parseColor(_s(v, 'colour', '#e63946'));
  final sim = _mediaSimulateOne(base, type);
  final image = img.Image(width: 320, height: 200, numChannels: 4);
  img.fill(image, color: sim.imgColor);
  final swatch = img.Image(width: 160, height: 200, numChannels: 4);
  img.fill(swatch, color: base.imgColor);
  img.compositeImage(image, swatch, dstX: 0, dstY: 0);
  return TptResult(
    output: 'Original:  ${base.hex()}\nSimulated ($type): ${sim.hex()}\n\nLeft half is the original colour; right half is how it appears under simulated $type.',
    detail: '${base.hex()} under $type appears as ${sim.hex()}.',
    artifacts: [TptArtifact(name: 'colour-sim.png', bytes: img.encodePng(image), mime: 'image/png')],
    preview: TptPreview(kind: 'swatches', colors: [base.hex(), sim.hex()]),
    meta: {'original': base.hex(), 'simulated': sim.hex(), 'type': type},
  );
}

// ── Image edits ──────────────────────────────────────────────────────────

img.Image _mediaFlatten(img.Image src, _Rgb bg) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  img.fill(out, color: bg.imgColor);
  img.compositeImage(out, src, dstX: 0, dstY: 0);
  return out;
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsColourBlindnessSim() => [
        _choice('mode', 'Mode', 'color|image', def: 'color'),
        _col('colour', 'Color', def: '#e63946'),
        _choice('type', 'Vision type',
            'normal|protanopia|deuteranopia|tritanopia|achromatopsia',
            def: 'deuteranopia'),
        _file('image', 'Image (image mode)', imageOnly: true),
      ];
