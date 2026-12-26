part of '../../text_processing_toolkit_service.dart';

/// Base Converter — tool implementation (number-base).

BigInt _tptParseBigInt(String raw, int radix) {
  var s = raw.trim().replaceAll('_', '').replaceAll(' ', '');
  if (s.isEmpty) throw ArgumentError('Empty number');
  if (radix == 16 && (s.startsWith('0x') || s.startsWith('0X'))) s = s.substring(2);
  if (radix == 2 && (s.startsWith('0b') || s.startsWith('0B'))) s = s.substring(2);
  try {
    if (s.startsWith('-')) {
      return -BigInt.parse(s.substring(1), radix: radix);
    }
    return BigInt.parse(s, radix: radix);
  } on FormatException {
    throw ArgumentError('"$raw" is not a valid base-$radix number.');
  }
}

TptResult _tptNumberBase(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  final fromBase = int.tryParse(_s(v, 'fromBase', '10')) ?? 10;
  final toBase = int.tryParse(_s(v, 'toBase', '16')) ?? 16;
  final sb = StringBuffer();
  if (input.isNotEmpty) {
    final value = _tptParseBigInt(input, fromBase);
    String fmt(BigInt n, int radix) {
      final neg = n.isNegative;
      final abs = n.abs().toRadixString(radix).toUpperCase();
      return neg ? '-$abs' : abs;
    }
    final prefix = toBase == 16 ? '0x' : toBase == 2 ? '0b' : toBase == 8 ? '0o' : '';
    sb.writeln('NUMBER CONVERSION');
    sb.writeln('  Input:     $input (base $fromBase) = ${value.toString()} (decimal)');
    sb.writeln('  Decimal:   ${fmt(value, 10)}');
    sb.writeln('  Binary:    ${fmt(value, 2)}');
    sb.writeln('  Octal:     ${fmt(value, 8)}');
    sb.writeln('  Hex:       ${fmt(value, 16)}');
    sb.writeln('  Base $toBase:  $prefix${fmt(value, toBase)}');
    sb.writeln('  Bits:      ${value.abs() == BigInt.zero ? 1 : value.abs().bitLength}');
  }
  final aRaw = _s(v, 'bitwiseA').trim();
  final bRaw = _s(v, 'bitwiseB').trim();
  if (aRaw.isNotEmpty) {
    final a = _tptParseBigInt(aRaw, 10);
    final op = _s(v, 'bitwiseOp', 'AND');
    final shift = _i(v, 'shiftAmount', 1);
    BigInt? res;
    BigInt? b;
    String sym = op;
    switch (op) {
      case 'AND':
        b = _tptParseBigInt(bRaw, 10);
        res = a & b;
        sym = '&';
      case 'OR':
        b = _tptParseBigInt(bRaw, 10);
        res = a | b;
        sym = '|';
      case 'XOR':
        b = _tptParseBigInt(bRaw, 10);
        res = a ^ b;
        sym = '^';
      case 'NOT':
        res = ~a;
        sym = '~';
      case 'SHL':
        res = a << shift;
        sym = '<<';
      case 'SHR':
        res = a >> shift;
        sym = '>>';
    }
    if (res != null) {
      sb.writeln('');
      sb.writeln('BITWISE');
      sb.writeln(op == 'NOT' || op == 'SHL' || op == 'SHR'
          ? '  $a $sym ${op == 'NOT' ? '' : shift} = ${res.toString()}'
          : '  $a $sym $b = ${res.toString()}');
      sb.writeln('  Binary: ${res.toRadixString(2)}');
      sb.writeln('  Hex:    ${res.abs().toRadixString(16).toUpperCase()}');
    }
  }
  if (sb.isEmpty) return const TptResult(output: '', detail: 'Enter a number to convert.');
  return TptResult(output: sb.toString().trimRight(), detail: 'Conversion complete.');
}

// ── Password generator ─────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsNumberBase() => [
        _txt('input', 'Number', def: '255'),
        _choice('fromBase', 'Input base', '10|2|8|16', def: '10'),
        _choice('toBase', 'Output base', '16|10|2|8|36', def: '16'),
        _txt('bitwiseA', 'Bitwise A', def: '12'),
        _txt('bitwiseB', 'Bitwise B', def: '10'),
        _choice('bitwiseOp', 'Bitwise operation',
            'AND|OR|XOR|NOT|SHL|SHR', def: 'AND'),
        _num('shiftAmount', 'Shift amount', def: 1, min: 0, max: 63),
      ];
