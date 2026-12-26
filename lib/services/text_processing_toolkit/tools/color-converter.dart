part of '../../text_processing_toolkit_service.dart';

/// Color Converter — tool implementation (color-converter).

TptResult _tptColorConverter(Map<String, dynamic> v) {
  final custom = _s(v, 'custom').trim();
  final picker = _s(v, 'picker', '#1ea54c');
  final source = custom.isNotEmpty ? custom : picker;
  final c = _parseColor(source);
  final r = c.r, g = c.g, b = c.b;
  final hsl = _rgbToHsl(c);
  final hsv = _rgbToHsv(c);
  final oklch = _rgbToOklch(c);
  final maxV = math.max(r, math.max(g, b)) / 255;
  final minV = math.min(r, math.min(g, b)) / 255;
  final k = 1 - maxV;
  final cM = k >= 1 ? 0.0 : (1 - r / 255 - k) / (1 - k);
  final mM = k >= 1 ? 0.0 : (1 - g / 255 - k) / (1 - k);
  final yM = k >= 1 ? 0.0 : (1 - b / 255 - k) / (1 - k);
  final hwbH = hsl[0];
  final hwbW = minV;
  final hwbB = 1 - maxV;
  final hex = c.hex(alpha: c.a < 1);
  String pct(double x) => '${(x * 100).round()}%';
  final out = <String>[
    'HEX:    $hex',
    'RGB:    rgb($r, $g, $b)',
    'RGBA:   rgba($r, $g, $b, ${_formatNum(c.a, maxDecimals: 3)})',
    'HSL:    hsl(${_formatNum(hsl[0], maxDecimals: 1)}, ${pct(hsl[1])}, ${pct(hsl[2])})',
    'HSLA:   hsla(${_formatNum(hsl[0], maxDecimals: 1)}, ${pct(hsl[1])}, ${pct(hsl[2])}, ${_formatNum(c.a, maxDecimals: 3)})',
    'HSV:    hsv(${_formatNum(hsv[0], maxDecimals: 1)}, ${pct(hsv[1])}, ${pct(hsv[2])})',
    'HWB:    hwb(${_formatNum(hwbH, maxDecimals: 1)}, ${pct(hwbW)}, ${pct(hwbB)})',
    'CMYK:   cmyk(${pct(cM)}, ${pct(mM)}, ${pct(yM)}, ${pct(k)})',
    'OKLCH:  oklch(${(oklch[0] * 100).toStringAsFixed(1)}% ${oklch[1].toStringAsFixed(3)} ${oklch[2].toStringAsFixed(1)})',
    'Luminance: ${c.luminance.toStringAsFixed(4)}',
    'CSS:    background-color: $hex;',
  ];
  return TptResult(
    output: out.join('\n'),
    detail: 'Converted $source to ${out.length - 2} color formats.',
    preview: TptPreview(kind: 'swatches', colors: [c.hex()]),
  );
}

// ── CSV ↔ JSON ─────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsColorConverter() => [
        _col('picker', 'Color', def: '#1ea54c'),
        _txt('custom', 'Or enter any color (hex, rgb, hsl, name)',
            def: ''),
      ];
