part of '../../text_processing_toolkit_service.dart';

/// PX to REM — tool implementation (px-to-rem).

TptResult _tptPxToRem(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'px-to-rem');
  final baseRaw = _d(v, 'baseSize', 16);
  final base = baseRaw <= 0 ? 16.0 : baseRaw;
  final pxText = _s(v, 'pxValue').trim();
  final remText = _s(v, 'remValue').trim();
  final bulk = _s(v, 'bulkInput');
  final clampMin = _d(v, 'clampMin', 16);
  final clampMax = _d(v, 'clampMax', 24);
  final clampMinVw = _d(v, 'clampMinVw', 375);
  final clampMaxVw = _d(v, 'clampMaxVw', 1440);
  final sb = StringBuffer();
  sb.writeln('Base font size: ${_formatNum(base)} px  (1rem = ${_formatNum(base)}px)');
  if (mode == 'px-to-rem') {
    final px = double.tryParse(pxText.replaceAll('px', ''));
    if (px != null) {
      sb.writeln('${_formatNum(px)}px = ${_formatNum(px / base, maxDecimals: 4)}rem');
    }
  } else if (mode == 'rem-to-px') {
    final rem = double.tryParse(remText.replaceAll('rem', ''));
    if (rem != null) {
      sb.writeln('${_formatNum(rem)}rem = ${_formatNum(rem * base, maxDecimals: 4)}px');
    }
  } else {
    final px = double.tryParse(pxText.replaceAll('px', ''));
    final rem = double.tryParse(remText.replaceAll('rem', ''));
    if (px != null) sb.writeln('${_formatNum(px)}px = ${_formatNum(px / base, maxDecimals: 4)}rem');
    if (rem != null) sb.writeln('${_formatNum(rem)}rem = ${_formatNum(rem * base, maxDecimals: 4)}px');
  }
  if (bulk.trim().isNotEmpty) {
    sb.writeln('');
    sb.writeln('BULK CONVERSION');
    for (final token in bulk.split(RegExp(r'[,\s]+'))) {
      final t = token.trim();
      if (t.isEmpty) continue;
      if (t.endsWith('rem')) {
        final x = double.tryParse(t.substring(0, t.length - 3));
        if (x != null) sb.writeln('  $t  →  ${_formatNum(x * base, maxDecimals: 4)}px');
      } else {
        final x = double.tryParse(t.replaceAll('px', ''));
        if (x != null) sb.writeln('  ${_formatNum(x)}px  →  ${_formatNum(x / base, maxDecimals: 4)}rem');
      }
    }
  }
  sb.writeln('');
  sb.writeln('FLUID CLAMP');
  sb.writeln('  min: ${_formatNum(clampMin)}px = ${_formatNum(clampMin / base, maxDecimals: 4)}rem');
  sb.writeln('  max: ${_formatNum(clampMax)}px = ${_formatNum(clampMax / base, maxDecimals: 4)}rem');
  sb.writeln('  viewport: ${_formatNum(clampMinVw)}px → ${_formatNum(clampMaxVw)}px');
  sb.writeln('  CSS: font-size: ${_tptClampCss(clampMin, clampMax, clampMinVw, clampMaxVw, base)};');
  return TptResult(output: sb.toString().trimRight(), detail: 'Converted px/rem values.');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPxToRem() => [
        _choice('mode', 'Mode', 'px-to-rem|rem-to-px'),
        _txt('pxValue', 'Pixels', def: '16'),
        _txt('remValue', 'REM', def: '1'),
        _num('baseSize', 'Base font size (px)', def: 16, min: 1),
        _txt('bulkInput', 'Bulk px values', def: '12, 16, 24, 32'),
        _num('clampMin', 'Clamp minimum (px)', def: 16),
        _num('clampMax', 'Clamp maximum (px)', def: 24),
        _num('clampMinVw', 'Clamp min viewport (px)', def: 375),
        _num('clampMaxVw', 'Clamp max viewport (px)', def: 1440),
      ];
