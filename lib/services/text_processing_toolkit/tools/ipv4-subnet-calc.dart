part of '../../text_processing_toolkit_service.dart';

/// IPv4 Subnet Calculator — tool implementation (ipv4-subnet-calc).

TptResult _netSubnetCalc(Map<String, dynamic> v) {
  final input = _s(v, 'input', '192.168.1.0/24').trim();
  if (input.isEmpty) throw ArgumentError('Enter an IPv4 address with optional CIDR prefix.');
  var ipPart = input;
  var prefix = 32;
  // Also accept "<ip> <dotted mask>" (e.g. "192.168.1.1 255.255.255.0").
  if (!input.contains('/') && input.contains(RegExp(r'\s'))) {
    final pair =
        input.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (pair.length == 2) {
      final maskValue = _netParseIpv4(pair[1]);
      final inverted = (~maskValue) & 0xFFFFFFFF;
      if (inverted & (inverted + 1) == 0) {
        ipPart = pair[0];
        prefix = 32 - inverted.bitLength;
      }
    }
  }
  if (input.contains('/')) {
    final bits = input.split('/');
    if (bits.length != 2) throw ArgumentError('Invalid CIDR notation: $input');
    ipPart = bits[0];
    final p = int.tryParse(bits[1].trim());
    if (p == null || p < 0 || p > 32) {
      throw ArgumentError('CIDR prefix must be between 0 and 32.');
    }
    prefix = p;
  }
  final ip = _netParseIpv4(ipPart);
  final mask = prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
  final wildcard = (~mask) & 0xFFFFFFFF;
  final network = ip & mask;
  final broadcast = network | wildcard;
  final totalHosts = prefix == 32 ? 1 : (1 << (32 - prefix));
  final usable = prefix == 32
      ? 1
      : totalHosts > 2
          ? totalHosts - 2
          : 0;
  final firstUsable = prefix >= 31 ? network : network + 1;
  final lastUsable = prefix >= 31 ? broadcast : broadcast - 1;
  final rows = <List<String>>[
    ['IP address', _netIpv4String(ip)],
    ['CIDR prefix', '/$prefix'],
    ['Subnet mask', _netIpv4String(mask)],
    ['Wildcard mask', _netIpv4String(wildcard)],
    ['Network address', _netIpv4String(network)],
    ['Broadcast address', _netIpv4String(broadcast)],
    ['First usable host', usable == 0 ? '(none — point-to-point / host route)' : _netIpv4String(firstUsable)],
    ['Last usable host', usable == 0 ? '(none)' : _netIpv4String(lastUsable)],
    ['Total addresses', totalHosts.toString()],
    ['Usable hosts', usable.toString()],
    ['Address class', _netIpClass(ip)],
    ['Private range', _netIsPrivate(ip) ? 'Yes (RFC 1918)' : 'No'],
  ];
  final sb = StringBuffer();
  sb.writeln('SUBNET CALCULATOR — $input');
  sb.writeln('─' * 56);
  for (final r in rows) {
    sb.writeln('${r[0].padRight(20)} ${r[1]}');
  }
  sb.writeln('');
  sb.writeln('Binary:');
  sb.writeln('  IP        ${_netBinary32(ip)}');
  sb.writeln('  Mask      ${_netBinary32(mask)}');
  sb.writeln('  Network   ${_netBinary32(network)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Network ${_netIpv4String(network)}/$prefix with $usable usable host${usable == 1 ? '' : 's'}.',
    meta: {
      'ip': _netIpv4String(ip),
      'prefix': prefix,
      'network': _netIpv4String(network),
      'broadcast': _netIpv4String(broadcast),
      'mask': _netIpv4String(mask),
      'usableHosts': usable,
    },
  );
}

String _netIpClass(int ip) {
  final first = (ip >> 24) & 255;
  if (first < 128) return 'A';
  if (first < 192) return 'B';
  if (first < 224) return 'C';
  if (first < 240) return 'D (multicast)';
  return 'E (experimental)';
}

bool _netIsPrivate(int ip) {
  final a = (ip >> 24) & 255;
  final b = (ip >> 16) & 255;
  return a == 10 ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 192 && b == 168) ||
      a == 127;
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsIpv4SubnetCalc() => [
        _txt('input', 'IPv4 address / CIDR', def: '192.168.1.0/24'),
      ];
