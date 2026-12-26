part of '../../text_processing_toolkit_service.dart';

/// Contrast Checker — tool implementation (contrast-checker).

TptResult _mediaContrast(Map<String, dynamic> v) {
  final bg = _parseColor(_s(v, 'background', '#1a1a2e'));
  final fg = _parseColor(_s(v, 'foreground', '#eaeaea'));
  double ratio(_Rgb a, _Rgb b) {
    final l1 = a.luminance, l2 = b.luminance;
    final hi = math.max(l1, l2), lo = math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }
  final r = ratio(fg, bg);
  String verdict(double threshold) => r >= threshold ? 'PASS' : 'FAIL';
  _Rgb? suggest;
  if (r < 4.5) {
    // Search moving foreground lightness toward whichever extreme helps.
    final hsl = _rgbToHsl(fg);
    for (var d = 1; d <= 100; d++) {
      for (final dir in [1, -1]) {
        final nl = (hsl[2] + dir * d * 0.01).clamp(0, 1).toDouble();
        final cand = _hslToRgb(hsl[0], hsl[1], nl);
        if (ratio(cand, bg) >= 4.5) {
          suggest = cand;
          break;
        }
      }
      if (suggest != null) break;
    }
  }
  final sb = StringBuffer();
  sb.writeln('CONTRAST CHECKER (WCAG 2.1)');
  sb.writeln('─' * 56);
  sb.writeln('Foreground: ${fg.hex()}');
  sb.writeln('Background: ${bg.hex()}');
  sb.writeln('Contrast ratio: ${r.toStringAsFixed(2)} : 1');
  sb.writeln('AA normal text (4.5:1):   ${verdict(4.5)}');
  sb.writeln('AA large text (3:1):     ${verdict(3)}');
  sb.writeln('AAA normal text (7:1):   ${verdict(7)}');
  sb.writeln('AAA large text (4.5:1):  ${verdict(4.5)}');
  if (suggest != null) {
    sb.writeln('');
    sb.writeln('Suggestion: use ${suggest.hex()} as the foreground to reach AA normal text.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Contrast ${r.toStringAsFixed(2)}:1 — AA normal ${r >= 4.5 ? 'passes' : 'fails'}.',
    preview: TptPreview(kind: 'swatches', colors: [fg.hex(), bg.hex()]),
    meta: {'ratio': r, 'aaNormal': r >= 4.5, 'aaLarge': r >= 3, 'aaaNormal': r >= 7},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsContrastChecker() => [
        _col('background', 'Background', def: '#1a1a2e'),
        _col('foreground', 'Foreground', def: '#eaeaea'),
      ];
