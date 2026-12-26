part of '../../text_processing_toolkit_service.dart';

/// Pixel Picker — tool implementation (pixel-picker).

TptResult _specialPixelPicker(Map<String, dynamic> v) {
  final colorRaw = _s(v, 'color').trim();
  final file = _f(v, 'image');
  if (colorRaw.isNotEmpty) {
    final color = _parseColor(colorRaw);
    final hsl = _rgbToHsl(color);
    final hsv = _rgbToHsv(color);
    return TptResult(
      output:
          'HEX:  ${color.hex()}\nRGB:  rgb(${color.r}, ${color.g}, ${color.b})\nRGBA: rgba(${color.r}, ${color.g}, ${color.b}, ${color.a.toStringAsFixed(2)})\nHSL:  hsl(${hsl[0].round()}, ${(hsl[1] * 100).round()}%, ${(hsl[2] * 100).round()}%)\nHSV:  hsv(${hsv[0].round()}, ${(hsv[1] * 100).round()}%, ${(hsv[2] * 100).round()}%)',
      detail: 'Colour details for ${color.hex()}.',
      preview: TptPreview(kind: 'swatches', colors: [color.hex()]),
      meta: {'hex': color.hex(), 'r': color.r, 'g': color.g, 'b': color.b},
    );
  }
  if (file != null && file.bytes.isNotEmpty) {
    final image = img.decodeImage(file.bytes);
    if (image != null) {
      final center = image.getPixel(image.width ~/ 2, image.height ~/ 2);
      final color = _Rgb(center.r.toInt(), center.g.toInt(), center.b.toInt());
      return TptResult(
        output:
            'Centre pixel: ${color.hex()}  rgb(${color.r}, ${color.g}, ${color.b})\nImage: ${image.width}×${image.height} px. Tap a pixel in the picker screen for exact coordinates.',
        detail: 'Centre-pixel colour ${color.hex()}.',
        preview: TptPreview(kind: 'swatches', colors: [color.hex()]),
        meta: {'hex': color.hex()},
      );
    }
  }
  return const TptResult(
    output:
        'Pixel picker — open an image and tap any pixel to copy its HEX/RGB values with coordinates.',
    detail: 'Interactive pixel picker screen.',
  );
}

// ── Emoji picker dataset ─────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsPixelPicker() => [];
