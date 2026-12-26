part of '../../text_processing_toolkit_service.dart';

/// IPv4 Converter — tool implementation (ipv4-converter).

TptResult _netIpv4Converter(Map<String, dynamic> v) {
  final input = _s(v, 'input', '192.168.1.1').trim();
  final mode = _s(v, 'mode', 'ipv4');
  if (mode == 'int') {
    final n = int.tryParse(input.replaceAll(RegExp(r'[^0-9-]'), ''));
    if (n == null || n < 0 || n > 4294967295) {
      throw ArgumentError('The integer must be between 0 and 4294967295.');
    }
    return TptResult(
      output: '${_netIpv4String(n)}\n\nDecimal integer: $n\nBinary:          ${_netBinary32(n)}\nHexadecimal:       0x${n.toRadixString(16).padLeft(8, '0')}',
      detail: '$n = ${_netIpv4String(n)}.',
      meta: {'ipv4': _netIpv4String(n), 'int': n},
    );
  }
  final value = _netParseIpv4(input);
  return TptResult(
    output: 'IPv4:            ${_netIpv4String(value)}\nDecimal integer: $value\nBinary:          ${_netBinary32(value)}\nHexadecimal:       0x${value.toRadixString(16).padLeft(8, '0')}\nOctal (dotted):    ${(value >> 24).toRadixString(8).padLeft(3, '0')}.${((value >> 16) & 255).toRadixString(8).padLeft(3, '0')}.${((value >> 8) & 255).toRadixString(8).padLeft(3, '0')}.${(value & 255).toRadixString(8).padLeft(3, '0')}',
    detail: '${_netIpv4String(value)} = $value.',
    meta: {'ipv4': _netIpv4String(value), 'int': value},
  );
}

// ── IPv6 / MAC ─────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsIpv4Converter() => [
        _txt('input', 'IPv4 address or integer', def: '192.168.1.1'),
        _choice('mode', 'Mode', 'ipv4|int', def: 'ipv4'),
      ];
