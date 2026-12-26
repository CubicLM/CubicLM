part of '../../text_processing_toolkit_service.dart';

/// ETA Calculator — tool implementation (eta-calculator).

TptResult _mathEta(Map<String, dynamic> v) {
  final total = _d(v, 'unitCount', 186);
  final perSpan = _d(v, 'unitPerTimeSpan', 3);
  final spanLen = _d(v, 'timeSpan', 5);
  final spanUnit = _s(v, 'timeSpanUnit', 'min');
  if (total < 0 || perSpan <= 0 || spanLen <= 0) {
    throw ArgumentError('Total units, units per span and span length must be positive.');
  }
  final unitSeconds = switch (spanUnit) {
    'ms' => 0.001,
    's' => 1.0,
    'h' => 3600.0,
    _ => 60.0,
  };
  final spanSeconds = spanLen * unitSeconds;
  final ratePerSecond = perSpan / spanSeconds;
  final etaSeconds = total / ratePerSecond;
  final perUnitSeconds = 1 / ratePerSecond;
  final finish = DateTime.now().add(Duration(milliseconds: (etaSeconds * 1000).round()));
  final sb = StringBuffer();
  sb.writeln('ETA CALCULATOR');
  sb.writeln('─' * 56);
  sb.writeln('Total units:       ${_mathFormat(total)}');
  sb.writeln('Rate:              ${_mathFormat(perSpan)} units per ${_mathFormat(spanLen)} $spanUnit');
  sb.writeln('Time per unit:     ${_mathFormat(perUnitSeconds)}s');
  sb.writeln('Estimated total:   ${_mathFormatDuration(etaSeconds)}');
  sb.writeln('Finish (from now): ${finish.toString().substring(0, 19)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${_mathFormat(total)} units at ${_mathFormat(ratePerSecond)}/s take about ${_mathFormatDuration(etaSeconds)}.',
    meta: {'etaSeconds': etaSeconds, 'perUnitSeconds': perUnitSeconds, 'ratePerSecond': ratePerSecond},
  );
}

// ── Symbolic algebra (polynomial core) ───────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsEtaCalculator() => [
        _num('unitCount', 'Total units', def: 186, min: 0),
        _num('unitPerTimeSpan', 'Units per span', def: 3, min: 0),
        _num('timeSpan', 'Time span length', def: 5, min: 0),
        _choice('timeSpanUnit', 'Time span unit', 'ms|s|min|h', def: 'min'),
      ];
