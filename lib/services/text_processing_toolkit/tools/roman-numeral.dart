part of '../../text_processing_toolkit_service.dart';

/// Roman Numeral — tool implementation (roman-numeral).

String _tptIntToRoman(int n) {
  if (n < 1 || n > 3999) {
    throw ArgumentError('Number must be between 1 and 3999.');
  }
  const map = <List<Object>>[
    [1000, 'M'], [900, 'CM'], [500, 'D'], [400, 'CD'],
    [100, 'C'], [90, 'XC'], [50, 'L'], [40, 'XL'],
    [10, 'X'], [9, 'IX'], [5, 'V'], [4, 'IV'], [1, 'I'],
  ];
  final sb = StringBuffer();
  var rem = n;
  for (final pair in map) {
    final val = pair[0] as int;
    final sym = pair[1] as String;
    while (rem >= val) {
      sb.write(sym);
      rem -= val;
    }
  }
  return sb.toString();
}

int _tptRomanToInt(String raw) {
  final s = raw.trim().toUpperCase();
  if (s.isEmpty) throw ArgumentError('Enter a Roman numeral.');
  const map = <String, int>{
    'I': 1, 'V': 5, 'X': 10, 'L': 50, 'C': 100, 'D': 500, 'M': 1000,
  };
  var total = 0;
  var prev = 0;
  for (var i = s.length - 1; i >= 0; i--) {
    final ch = s[i];
    final cur = map[ch];
    if (cur == null) {
      throw ArgumentError('Invalid Roman numeral character: $ch');
    }
    total += cur < prev ? -cur : cur;
    prev = cur;
  }
  if (total < 1 || total > 3999 || _tptIntToRoman(total) != s) {
    throw ArgumentError('Invalid Roman numeral: $raw');
  }
  return total;
}

TptResult _tptRomanNumeralTool(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  final mode = _s(v, 'mode', 'n2r');
  if (input.isEmpty) throw ArgumentError('Enter a number or Roman numeral.');
  if (mode == 'r2n') {
    final n = _tptRomanToInt(input);
    return TptResult(
      output: n.toString(),
      detail: 'Roman numeral ${input.toUpperCase()} = $n.',
    );
  }
  final n = int.tryParse(input);
  if (n == null) throw ArgumentError('Invalid number: $input');
  final roman = _tptIntToRoman(n);
  return TptResult(
    output: roman,
    detail: '$n = $roman.',
    meta: {'value': n, 'roman': roman},
  );
}

// ── Base64 file ──────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsRomanNumeral() => [
        _txt('input', 'Number or Roman numeral', def: '42'),
        _choice('mode', 'Mode', 'n2r|r2n'),
      ];
