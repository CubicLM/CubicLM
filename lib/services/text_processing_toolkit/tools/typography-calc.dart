part of '../../text_processing_toolkit_service.dart';

/// Typography Calculator — tool implementation (typography-calc).

double _tptUnitToPx(double value, String unit, double baseFontSize) {
  switch (unit.toLowerCase()) {
    case 'px':
      return value;
    case 'pt':
      return value * 96 / 72;
    case 'pc':
      return value * 16;
    case 'in':
      return value * 96;
    case 'cm':
      return value * 96 / 2.54;
    case 'mm':
      return value * 96 / 25.4;
    case 'em':
    case 'rem':
      return value * baseFontSize;
    case 'agate':
      return value * 5.5 * 96 / 72;
    case 'cicero':
      return value * 12 * 96 / 72;
    default:
      return value;
  }
}

TptResult _tptTypographyCalc(Map<String, dynamic> v) {
  final rawValue = _d(v, 'inputValue', 16);
  final inputUnit = _s(v, 'inputUnit', 'px');
  final base = math.max(1.0, _d(v, 'baseFontSize', 16));
  final scaleBase = math.max(1.0, _d(v, 'scaleBase', 16));
  final ratio = math.max(1.01, _d(v, 'scaleRatio', 1.25));
  final stepsUp = _i(v, 'scaleUp', 5).clamp(0, 12);
  final stepsDown = _i(v, 'scaleDown', 3).clamp(0, 12);
  final scaleUnit = _s(v, 'scaleUnit', 'px');
  final clampMin = _d(v, 'clampMin', 16);
  final clampMax = _d(v, 'clampMax', 24);
  final clampMinVw = _d(v, 'clampMinVw', 375);
  final clampMaxVw = _d(v, 'clampMaxVw', 1440);

  final px = _tptUnitToPx(rawValue, inputUnit, base);
  String fromPx(double p, String unit) {
    switch (unit) {
      case 'rem':
      case 'em':
        return _formatNum(p / base, maxDecimals: 4);
      case 'pt':
        return _formatNum(p * 0.75, maxDecimals: 4);
      default:
        return _formatNum(p, maxDecimals: 4);
    }
  }

  final sb = StringBuffer();
  sb.writeln('UNIT CONVERSION');
  sb.writeln('  Input: ${_formatNum(rawValue)} $inputUnit = ${_formatNum(px, maxDecimals: 4)} px');
  for (final u in ['px', 'pt', 'pc', 'in', 'cm', 'mm', 'em', 'rem']) {
    late double val;
    switch (u) {
      case 'px':
        val = px;
      case 'pt':
        val = px * 72 / 96;
      case 'pc':
        val = px / 16;
      case 'in':
        val = px / 96;
      case 'cm':
        val = px * 2.54 / 96;
      case 'mm':
        val = px * 25.4 / 96;
      case 'em':
      case 'rem':
        val = px / base;
      default:
        val = px;
    }
    sb.writeln('  ${u.padRight(4)} ${_formatNum(val, maxDecimals: 4)}');
  }
  sb.writeln('');
  sb.writeln('TYPE SCALE  (base ${_formatNum(scaleBase)}px, ratio ${_formatNum(ratio, maxDecimals: 3)})');
  String scaleLine(double p) {
    final v = fromPx(p, scaleUnit);
    return '${v.padLeft(9)} $scaleUnit   ${_formatNum(p, maxDecimals: 2)} px';
  }
  for (var i = stepsUp; i >= 1; i--) {
    final p = scaleBase * math.pow(ratio, i);
    sb.writeln('  +$i  ${scaleLine(p)}');
  }
  sb.writeln('   0  ${scaleLine(scaleBase)}');
  for (var i = 1; i <= stepsDown; i++) {
    final p = scaleBase / math.pow(ratio, i);
    sb.writeln('  -$i  ${scaleLine(p)}');
  }
  sb.writeln('');
  sb.writeln('FLUID CLAMP');
  sb.writeln('  CSS: font-size: ${_tptClampCss(clampMin, clampMax, clampMinVw, clampMaxVw, base)};');
  return TptResult(output: sb.toString().trimRight(), detail: 'Typography values calculated.');
}

// ── Extractors ─────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsTypographyCalc() => [
        _txt('inputValue', 'Value', def: '16'),
        _choice('inputUnit', 'Input unit',
            'px|pt|pc|in|cm|mm|em|rem|agate|cicero',
            def: 'px'),
        _num('baseFontSize', 'Base font size (px)', def: 16, min: 1),
        _num('scaleBase', 'Scale base (px)', def: 16, min: 1),
        _num('scaleRatio', 'Scale ratio', def: 1.25, min: 1.01),
        _num('scaleUp', 'Steps up', def: 5, min: 0, max: 12),
        _num('scaleDown', 'Steps down', def: 3, min: 0, max: 12),
        _choice('scaleUnit', 'Scale units', 'px|rem|em|pt', def: 'px'),
        _num('clampMin', 'Clamp minimum (px)', def: 16),
        _num('clampMax', 'Clamp maximum (px)', def: 24),
        _num('clampMinVw', 'Clamp min viewport (px)', def: 375),
        _num('clampMaxVw', 'Clamp max viewport (px)', def: 1440),
      ];
