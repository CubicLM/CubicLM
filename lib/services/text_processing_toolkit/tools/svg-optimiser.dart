part of '../../text_processing_toolkit_service.dart';

/// SVG Optimiser — tool implementation (svg-optimiser).

TptResult _mediaSvgOptimiser(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  final precision = _i(v, 'floatPrecision', 3).clamp(0, 8);
  final multipass = _b(v, 'multipass', true);
  if (input.trim().isEmpty) throw ArgumentError('Enter SVG markup.');
  String roundNumbers(String s) {
    return s.replaceAllMapped(RegExp(r'-?\d+\.\d+|-?\d+\.|\.\d+'), (m) {
      final value = double.tryParse(m[0]!) ?? 0;
      var out = value.toStringAsFixed(precision);
      if (out.contains('.')) {
        out = out.replaceFirst(RegExp(r'0+$'), '');
        if (out.endsWith('.')) out = out.substring(0, out.length - 1);
      }
      if (out == '-0' || out == '') out = '0';
      return out;
    });
  }
  String pass(String s) {
    var out = s;
    out = out.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    out = out.replaceAll(RegExp(r'\s+'), ' ');
    out = out.replaceAll(RegExp(r'>\s+<'), '><');
    out = roundNumbers(out);
    // Drop empty attributes and redundant defaults.
    out = out.replaceAll(RegExp(r'\s+xmlns:xlink="[^"]*"'), '');
    out = out.replaceAll(RegExp(r'\s+id=""'), '');
    return out.trim();
  }
  var out = pass(input);
  if (multipass) out = pass(out);
  final before = utf8.encode(input).length;
  final after = utf8.encode(out).length;
  final savedPct = before == 0 ? 0.0 : (before - after) / before * 100;
  return TptResult(
    output: out,
    detail: 'SVG optimized: $before → $after bytes (${savedPct.toStringAsFixed(1)}% smaller, precision $precision${multipass ? ', multipass' : ''}).',
    artifacts: [TptArtifact(name: 'optimized.svg', bytes: _textBytes(out), mime: 'image/svg+xml')],
    meta: {'before': before, 'after': after, 'savedPct': savedPct},
  );
}

// ── Palette collection (curated dataset) ────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsSvgOptimiser() => [
        _mult('input', 'SVG input',
            def:
                '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100" viewBox="0 0 200 100">\n  <!-- comment -->\n  <rect x="10.0000" y="10.0000" width="180.000" height="80.000" fill="#ff0000" />\n  <circle cx="100.12345" cy="50.98765" r="24.0000" fill="#00ff00" />\n</svg>',
            rows: 7),
        _num('floatPrecision', 'Float precision', def: 3, min: 0, max: 8),
        _bool('multipass', 'Multipass optimisation', def: true),
      ];
