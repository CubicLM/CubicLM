part of '../../text_processing_toolkit_service.dart';

/// Percentage Calculator — tool implementation (percentage-calc).

TptResult _mathPercentage(Map<String, dynamic> v) {
  final x = _mathParseNum(_s(v, 'x', '200'), 'X');
  final p = _mathParseNum(_s(v, 'p', '15'), 'P');
  final nx = _mathParseNum(_s(v, 'nX', '25'), 'Part value');
  final ny = _mathParseNum(_s(v, 'nY', '200'), 'Whole value');
  final from = _mathParseNum(_s(v, 'from', '100'), 'From value');
  final to = _mathParseNum(_s(v, 'to', '120'), 'To value');
  final part = x * p / 100;
  final whole = p == 0 ? double.nan : x * 100 / p;
  final ratioPct = ny == 0 ? double.nan : nx / ny * 100;
  final diff = to - from;
  final diffPct = from == 0 ? double.nan : diff / from * 100;
  final sb = StringBuffer();
  sb.writeln('PERCENTAGE CALCULATOR');
  sb.writeln('─' * 56);
  sb.writeln('$p% of $x = ${_mathFormat(part)}');
  sb.writeln('$x is $p% of ${_mathFormat(whole)}');
  sb.writeln('$nx is ${_mathFormat(ratioPct)}% of $ny');
  sb.writeln('Change from $from to $to: ${_mathFormat(diff)} (${_mathFormat(diffPct)}%)');
  sb.writeln('Increase $x by $p%: ${_mathFormat(x + part)}');
  sb.writeln('Decrease $x by $p%: ${_mathFormat(x - part)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$p% of $x = ${_mathFormat(part)}; $nx is ${_mathFormat(ratioPct)}% of $ny.',
    meta: {'part': part, 'whole': whole, 'ratioPct': ratioPct, 'changePct': diffPct},
  );
}

// ── ETA calculator ───────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsPercentageCalc() => [
        _txt('x', 'X (base value)', def: '200'),
        _txt('p', 'P (percent)', def: '15'),
        _txt('nX', 'Part value', def: '25'),
        _txt('nY', 'Whole value', def: '200'),
        _txt('from', 'From value', def: '100'),
        _txt('to', 'To value', def: '120'),
      ];
