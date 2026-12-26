part of '../../text_processing_toolkit_service.dart';

/// IPv6 ULA Generator — tool implementation (ipv6-generator).

String _netCompressIpv6(String expanded) {
  final groups = expanded.split(':');
  var bestStart = -1;
  var bestLen = 0;
  var curStart = -1;
  var curLen = 0;
  for (var i = 0; i < 8; i++) {
    if (groups[i] == '0000') {
      if (curStart < 0) {
        curStart = i;
        curLen = 1;
      } else {
        curLen++;
      }
      if (curLen > bestLen) {
        bestLen = curLen;
        bestStart = curStart;
      }
    } else {
      curStart = -1;
      curLen = 0;
    }
  }
  String shortGroup(String g) {
    final t = g.replaceFirst(RegExp(r'^0+'), '');
    return t.isEmpty ? '0' : t;
  }
  if (bestLen < 2) return groups.map(shortGroup).join(':');
  final left = groups.sublist(0, bestStart).map(shortGroup).join(':');
  final right = groups.sublist(bestStart + bestLen).map(shortGroup).join(':');
  if (left.isEmpty && right.isEmpty) return '::';
  if (left.isEmpty) return '::$right';
  if (right.isEmpty) return '$left::';
  return '$left::$right';
}

TptResult _netIpv6Generator(Map<String, dynamic> v) {
  final macRaw = _s(v, 'mac', '20:37:06:12:34:56').trim();
  final count = _i(v, 'count', 3).clamp(1, 50);
  final mac = macRaw.isEmpty ? null : _netParseMac(macRaw);
  if (macRaw.isNotEmpty && mac == null) {
    throw ArgumentError('Invalid MAC address: $macRaw');
  }
  String iidFromMac(List<int> m) {
    final oui = [m[0] ^ 0x02, m[1], m[2]];
    final nic = [m[3], m[4], m[5]];
    final groups = [
      (oui[0] << 8) | oui[1],
      (oui[2] << 8) | 0xFF,
      (0xFE << 8) | nic[0],
      (nic[1] << 8) | nic[2],
    ];
    return groups.map((g) => g.toRadixString(16).padLeft(4, '0')).join(':');
  }

  String randomIid() => List.generate(4, (_) => _secureRandom.nextInt(65536))
      .map((g) => g.toRadixString(16).padLeft(4, '0'))
      .join(':');

  final ulaPrefix1 = _secureRandom.nextInt(65536);
  final ulaPrefix2 = _secureRandom.nextInt(65536);
  final ulaPrefix3 = (_secureRandom.nextInt(256) << 8) | _secureRandom.nextInt(256);
  String ulaGroup(int g) => g.toRadixString(16).padLeft(4, '0');
  final lines = <String>[];
  for (var i = 0; i < count; i++) {
    final iid = mac != null ? iidFromMac(mac) : randomIid();
    final linkLocal = _netCompressIpv6('fe80:0000:0000:0000:${iid.split(':').join(':')}');
    final ula = _netCompressIpv6(
      'fd${ulaGroup(ulaPrefix1).substring(2)}:${ulaGroup(ulaPrefix2)}:${ulaGroup(ulaPrefix3)}:0001:${iid.split(':').join(':')}',
    );
    lines.add('Link-local: $linkLocal');
    lines.add('ULA (fd00::/8): $ula');
    if (i < count - 1) lines.add('');
  }
  return TptResult(
    output: lines.join('\n'),
    detail: 'Generated $count IPv6 link-local / ULA address pair${count == 1 ? '' : 's'}${mac != null ? ' from MAC ${_netFormatMac(mac, ':')}' : ''}.',
    meta: {'count': count},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsIpv6Generator() => [
        _txt('mac', 'MAC address (optional)', def: '20:37:06:12:34:56'),
        _num('count', 'ULA addresses', def: 3, min: 1, max: 50),
      ];
