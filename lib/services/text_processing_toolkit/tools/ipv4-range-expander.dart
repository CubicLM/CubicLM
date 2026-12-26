part of '../../text_processing_toolkit_service.dart';

/// IPv4 Range Expander — tool implementation (ipv4-range-expander).

TptResult _netRangeExpander(Map<String, dynamic> v) {
  final start = _netParseIpv4(_s(v, 'startIp', '192.168.1.1'));
  final end = _netParseIpv4(_s(v, 'endIp', '192.168.6.255'));
  if (end < start) {
    throw ArgumentError('End address must be greater than or equal to the start address.');
  }
  final total = end - start + 1;
  const cap = 4096;
  final sb = StringBuffer();
  sb.writeln('IPv4 RANGE: ${_netIpv4String(start)} → ${_netIpv4String(end)}  ($total address${total == 1 ? '' : 'es'})');
  sb.writeln('─' * 56);
  final shown = math.min(total, cap);
  for (var i = 0; i < shown; i++) {
    sb.writeln(_netIpv4String(start + i));
  }
  if (total > cap) {
    sb.writeln('… and ${total - cap} more addresses (truncated at $cap lines).');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Expanded range ${ _netIpv4String(start)}–${_netIpv4String(end)} ($total addresses).',
    meta: {'start': _netIpv4String(start), 'end': _netIpv4String(end), 'count': total},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsIpv4RangeExpander() => [
        _txt('startIp', 'Start IPv4', def: '192.168.1.1'),
        _txt('endIp', 'End IPv4', def: '192.168.6.255'),
      ];
