part of '../../text_processing_toolkit_service.dart';

/// Unit Converter — tool implementation (unit-converter).

const Map<String, Map<String, double>> _mathUnitFactors = {
  'length': {
    'meter': 1, 'metre': 1, 'm': 1,
    'kilometer': 1000, 'kilometre': 1000, 'km': 1000,
    'centimeter': 0.01, 'centimetre': 0.01, 'cm': 0.01,
    'millimeter': 0.001, 'millimetre': 0.001, 'mm': 0.001,
    'micrometer': 1e-6, 'micrometre': 1e-6, 'um': 1e-6, 'µm': 1e-6,
    'nanometer': 1e-9, 'nanometre': 1e-9, 'nm': 1e-9,
    'mile': 1609.344, 'mi': 1609.344,
    'yard': 0.9144, 'yd': 0.9144,
    'foot': 0.3048, 'feet': 0.3048, 'ft': 0.3048,
    'inch': 0.0254, 'in': 0.0254,
    'nautical mile': 1852, 'nmi': 1852,
    'light year': 9460730472580800, 'ly': 9460730472580800,
    'astronomical unit': 149597870700, 'au': 149597870700,
  },
  'weight': {
    'kilogram': 1, 'kg': 1,
    'gram': 0.001, 'g': 0.001,
    'milligram': 1e-6, 'mg': 1e-6,
    'metric ton': 1000, 'tonne': 1000, 't': 1000,
    'pound': 0.45359237, 'lb': 0.45359237,
    'ounce': 0.028349523125, 'oz': 0.028349523125,
    'stone': 6.35029318, 'st': 6.35029318,
    'carat': 0.0002, 'ct': 0.0002,
  },
  'data': {
    'bit': 0.125, 'b': 0.125,
    'byte': 1,
    'kilobyte': 1000, 'kb': 1000,
    'megabyte': 1000000, 'mb': 1000000,
    'gigabyte': 1000000000, 'gb': 1000000000,
    'terabyte': 1000000000000, 'tb': 1000000000000,
    'petabyte': 1000000000000000, 'pb': 1000000000000000,
    'kibibyte': 1024, 'kib': 1024,
    'mebibyte': 1048576, 'mib': 1048576,
    'gibibyte': 1073741824, 'gib': 1073741824,
    'tebibyte': 1099511627776, 'tib': 1099511627776,
  },
  'speed': {
    'meter per second': 1, 'm/s': 1, 'metre per second': 1,
    'kilometer per hour': 1 / 3.6, 'km/h': 1 / 3.6, 'kph': 1 / 3.6,
    'mile per hour': 0.44704, 'mph': 0.44704,
    'foot per second': 0.3048, 'ft/s': 0.3048, 'fps': 0.3048,
    'knot': 0.514444444, 'kn': 0.514444444, 'kt': 0.514444444,
  },
  'area': {
    'square meter': 1, 'square metre': 1, 'm2': 1, 'm²': 1,
    'square kilometer': 1000000, 'km2': 1000000, 'km²': 1000000,
    'hectare': 10000, 'ha': 10000,
    'acre': 4046.8564224, 'ac': 4046.8564224,
    'square mile': 2589988.110336, 'mi2': 2589988.110336, 'mi²': 2589988.110336,
    'square foot': 0.09290304, 'ft2': 0.09290304, 'ft²': 0.09290304,
    'square inch': 0.00064516, 'in2': 0.00064516, 'in²': 0.00064516,
    'are': 100,
  },
  'volume': {
    'cubic meter': 1, 'cubic metre': 1, 'm3': 1, 'm³': 1,
    'liter': 0.001, 'litre': 0.001, 'l': 0.001,
    'milliliter': 1e-6, 'millilitre': 1e-6, 'ml': 1e-6,
    'cubic centimeter': 1e-6, 'cm3': 1e-6, 'cm³': 1e-6, 'cc': 1e-6,
    'gallon (us)': 0.003785411784, 'gal': 0.003785411784,
    'gallon (uk)': 0.00454609,
    'quart': 0.000946352946,
    'pint': 0.000473176473,
    'cup': 0.0002365882365,
    'fluid ounce': 2.95735295625e-5, 'fl oz': 2.95735295625e-5,
    'tablespoon': 1.478676478125e-5, 'tbsp': 1.478676478125e-5,
    'teaspoon': 4.92892159375e-6, 'tsp': 4.92892159375e-6,
  },
  'time': {
    'second': 1, 'sec': 1, 's': 1,
    'millisecond': 0.001, 'ms': 0.001,
    'microsecond': 1e-6, 'us': 1e-6, 'µs': 1e-6,
    'minute': 60, 'min': 60,
    'hour': 3600, 'h': 3600, 'hr': 3600,
    'day': 86400, 'd': 86400,
    'week': 604800, 'wk': 604800,
    'month': 2592000,
    'year': 31557600, 'yr': 31557600,
  },
};

String _mathNormalizeUnit(String raw) {
  var u = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (u.endsWith('s') && u.length > 2) {
    final singular = u.substring(0, u.length - 1);
    if (!_mathUnitFactors.values.any((m) => m.containsKey(singular))) {
      u = singular;
    } else {
      u = singular;
    }
  }
  return u;
}

TptResult _mathUnitConverter(Map<String, dynamic> v) {
  final category = _s(v, 'category', 'length').toLowerCase();
  final value = _mathParseNum(_s(v, 'value', '1'), 'Value');
  final fromRaw = _s(v, 'fromUnit', 'meter');
  final toRaw = _s(v, 'toUnit', 'foot');
  final from = _mathNormalizeUnit(fromRaw);
  final to = _mathNormalizeUnit(toRaw);

  if (category == 'temperature') {
    double toCelsius(double val, String unit) {
      switch (unit) {
        case 'kelvin':
        case 'k':
          return val - 273.15;
        case 'fahrenheit':
        case 'f':
        case '°f':
          return (val - 32) * 5 / 9;
        case 'celsius':
        case 'c':
        case '°c':
        default:
          return val;
      }
    }
    double fromCelsius(double c, String unit) {
      switch (unit) {
        case 'kelvin':
        case 'k':
          return c + 273.15;
        case 'fahrenheit':
        case 'f':
        case '°f':
          return c * 9 / 5 + 32;
        default:
          return c;
      }
    }
    final c = toCelsius(value, from);
    final result = fromCelsius(c, to);
    return TptResult(
      output: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw\n\nKelvin: ${_mathFormat(c + 273.15)} K\nCelsius: ${_mathFormat(c)} °C\nFahrenheit: ${_mathFormat(c * 9 / 5 + 32)} °F',
      detail: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw.',
      meta: {'result': result, 'category': category},
    );
  }

  final table = _mathUnitFactors[category];
  if (table == null) throw ArgumentError('Unknown category: $category');
  final fromFactor = table[from];
  final toFactor = table[to];
  if (fromFactor == null) {
    throw ArgumentError('Unknown $category unit "$fromRaw". Available: ${table.keys.take(12).join(', ')}…');
  }
  if (toFactor == null) {
    throw ArgumentError('Unknown $category unit "$toRaw". Available: ${table.keys.take(12).join(', ')}…');
  }
  final base = value * fromFactor;
  final result = base / toFactor;
  return TptResult(
    output: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw',
    detail: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw.',
    meta: {'result': result, 'category': category, 'base': base},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsUnitConverter() => [
        _choice('category', 'Category',
            'length|weight|temperature|data|speed|area|volume|time', def: 'length'),
        _txt('value', 'Value', def: '1'),
        _txt('fromUnit', 'From unit', def: 'meter',
            hint: 'e.g. meter, kilometer, foot, mile'),
        _txt('toUnit', 'To unit', def: 'foot'),
      ];
