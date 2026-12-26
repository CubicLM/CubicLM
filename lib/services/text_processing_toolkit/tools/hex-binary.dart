part of '../../text_processing_toolkit_service.dart';

/// Hex / Binary — tool implementation (hex-binary).

TptResult _tptHexBinary(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'hex-enc');
  String out;
  switch (mode) {
    case 'hex-dec':
      out = _utf8Lossy(_hexToBytes(input));
    case 'bin-enc':
      out = utf8.encode(input).map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
    case 'bin-dec':
      final clean = input.replaceAll(RegExp(r'[^01]'), '');
      if (clean.length % 8 != 0) {
        throw ArgumentError('Invalid binary string: length must be a multiple of 8 bits.');
      }
      final bytes = <int>[];
      for (var i = 0; i < clean.length; i += 8) {
        bytes.add(int.parse(clean.substring(i, i + 8), radix: 2));
      }
      out = _utf8Lossy(bytes);
    default:
      out = _bytesToHex(utf8.encode(input));
  }
  return TptResult(
    output: out,
    detail: 'Converted using ${mode.replaceAll('-', ' ')}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsHexBinary() => [
        _mult('input', 'Input', def: 'Hello CubicLM'),
        _choice('mode', 'Mode',
            'hex-enc|hex-dec|bin-enc|bin-dec', def: 'hex-enc'),
      ];
