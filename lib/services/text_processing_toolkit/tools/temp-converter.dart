part of '../../text_processing_toolkit_service.dart';

/// Temperature Converter — tool implementation (temp-converter).

TptResult _mathTempConverter(Map<String, dynamic> v) {
  final value = _mathParseNum(_s(v, 'input', '300'), 'Temperature');
  final from = _s(v, 'fromUnit', 'kelvin').toLowerCase();
  final double celsius;
  switch (from) {
    case 'celsius':
    case 'c':
    case '°c':
      celsius = value;
      break;
    case 'fahrenheit':
    case 'f':
    case '°f':
      celsius = (value - 32) * 5 / 9;
      break;
    case 'kelvin':
    case 'k':
    default:
      celsius = value - 273.15;
  }
  final kelvin = celsius + 273.15;
  final fahrenheit = celsius * 9 / 5 + 32;
  final sb = StringBuffer();
  sb.writeln('TEMPERATURE CONVERSION — ${_mathFormat(value)} ($from)');
  sb.writeln('─' * 56);
  sb.writeln('Kelvin:      ${_mathFormat(kelvin)} K');
  sb.writeln('Celsius:     ${_mathFormat(celsius)} °C');
  sb.writeln('Fahrenheit:  ${_mathFormat(fahrenheit)} °F');
  sb.writeln('Rankine:     ${_mathFormat(kelvin * 9 / 5)} °R');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${_mathFormat(value)} $from = ${_mathFormat(celsius)} °C = ${_mathFormat(fahrenheit)} °F = ${_mathFormat(kelvin)} K.',
    meta: {'kelvin': kelvin, 'celsius': celsius, 'fahrenheit': fahrenheit},
  );
}

// ── Time calculator ──────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsTempConverter() => [
        _txt('input', 'Temperature', def: '300'),
        _choice('fromUnit', 'Scale', 'kelvin|celsius|fahrenheit', def: 'kelvin'),
      ];
