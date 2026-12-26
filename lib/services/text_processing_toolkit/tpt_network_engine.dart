part of '../text_processing_toolkit_service.dart';

/// Network and data tools: IPv4/IPv6 helpers, MAC utilities, IBAN
/// validation and phone number formatting.
Future<TptResult?> _runTptNetworkTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
) async {
  switch (slug) {
    case 'ipv4-range-expander':
      return _netRangeExpander(v);
    case 'ipv4-subnet-calc':
      return _netSubnetCalc(v);
    case 'ipv4-converter':
      return _netIpv4Converter(v);
    case 'ipv6-generator':
      return _netIpv6Generator(v);
    case 'mac-lookup':
      return _netMacLookup(v, data);
    case 'mac-generator':
      return _netMacGenerator(v);
    case 'iban-validator':
      return _netIbanValidator(v);
    case 'phone-formatter':
      return _netPhoneFormatter(v);
  }
  return null;
}

// ── IPv4 basics ──────────────────────────────────────────────────────────

int _netParseIpv4(String raw) {
  final s = raw.trim();
  final parts = s.split('.');
  if (parts.length != 4) throw ArgumentError('Invalid IPv4 address: $raw');
  var value = 0;
  for (final p in parts) {
    if (p.isEmpty || !RegExp(r'^\d+$').hasMatch(p)) {
      throw ArgumentError('Invalid IPv4 address: $raw');
    }
    final n = int.parse(p);
    if (n > 255) throw ArgumentError('Invalid IPv4 octet "$p" in $raw (must be 0–255).');
    value = (value << 8) | n;
  }
  return value;
}

String _netIpv4String(int value) =>
    '${(value >> 24) & 255}.${(value >> 16) & 255}.${(value >> 8) & 255}.${value & 255}';

String _netBinary32(int value) =>
    value.toUnsigned(32).toRadixString(2).padLeft(32, '0').replaceAllMapped(
          RegExp(r'.{8}'),
          (m) => '${m[0]} ',
        ).trim();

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

TptResult _netSubnetCalc(Map<String, dynamic> v) {
  final input = _s(v, 'input', '192.168.1.0/24').trim();
  if (input.isEmpty) throw ArgumentError('Enter an IPv4 address with optional CIDR prefix.');
  var ipPart = input;
  var prefix = 32;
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

List<int>? _netParseMac(String raw) {
  final hex = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
  if (hex.length != 12) return null;
  if (!RegExp(r'^[0-9A-Fa-f]{12}$').hasMatch(hex)) return null;
  return [
    for (var i = 0; i < 12; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}

String _netFormatMac(List<int> bytes, String separator) {
  String two(int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase();
  if (separator == 'none') return bytes.map(two).join().toLowerCase();
  if (separator == '.') {
    return [
      two(bytes[0]) + two(bytes[1]),
      two(bytes[2]) + two(bytes[3]),
      two(bytes[4]) + two(bytes[5]),
    ].join('.').toLowerCase();
  }
  if (separator == '-') return bytes.map(two).join('-');
  return bytes.map(two).join(':');
}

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

TptResult _netMacLookup(Map<String, dynamic> v, TptRuntimeData data) {
  final raw = _s(v, 'mac', '20:37:06:12:34:56').trim();
  final mac = _netParseMac(raw);
  if (mac == null) throw ArgumentError('Invalid MAC address: $raw');
  final ouiKey = mac.take(3).map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
  final vendor = data.oui[ouiKey];
  final sb = StringBuffer();
  sb.writeln('MAC LOOKUP');
  sb.writeln('─' * 56);
  sb.writeln('MAC address : ${_netFormatMac(mac, ':')}');
  sb.writeln('OUI prefix  : ${mac.take(3).map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(':')}');
  sb.writeln('Type        : ${mac[0].isEven ? 'Unicast' : 'Multicast'}${(mac[0] & 2) != 0 ? ' (locally administered)' : ' (globally unique)'}');
  sb.writeln('');
  if (vendor == null || vendor.trim().isEmpty) {
    sb.writeln('Vendor: Unknown OUI (not found in the bundled IEEE registry excerpt).');
    sb.writeln('Note: OUI assignment is only known for registered prefixes.');
  } else {
    final lines = vendor.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    sb.writeln('Vendor: ${lines.isEmpty ? vendor : lines.first}');
    if (lines.length > 1) {
      sb.writeln('Address: ${lines.skip(1).join(', ')}');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: vendor == null
        ? 'OUI $ouiKey not found in the registry.'
        : 'Vendor for OUI $ouiKey found.',
    meta: {'oui': ouiKey, 'vendor': vendor},
  );
}

TptResult _netMacGenerator(Map<String, dynamic> v) {
  final count = _i(v, 'count', 5).clamp(1, 100);
  final prefixRaw = _s(v, 'prefix', '64:16:7F').trim();
  final upper = _b(v, 'upper', true);
  final separator = _s(v, 'separator', ':');
  List<int>? prefix;
  if (prefixRaw.isNotEmpty) {
    final hex = prefixRaw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
    if (hex.length == 6) {
      prefix = [for (var i = 0; i < 6; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
    } else if (hex.length < 6 && hex.isNotEmpty && hex.length % 2 == 0) {
      prefix = [for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
    } else {
      throw ArgumentError('OUI prefix must be 1–3 bytes (e.g. 64:16:7F).');
    }
  }
  final lines = <String>[];
  for (var i = 0; i < count; i++) {
    final bytes = <int>[
      if (prefix != null) ...prefix,
      for (var j = (prefix?.length ?? 0); j < 6; j++) _secureRandom.nextInt(256),
    ];
    // Ensure unicast, globally unique when generating the first octet.
    if (prefix == null) bytes[0] = (bytes[0] & 0xFE) | 0x00;
    var mac = _netFormatMac(bytes, separator);
    if (!upper) mac = mac.toLowerCase();
    lines.add(mac);
  }
  return TptResult(
    output: lines.join('\n'),
    detail: 'Generated $count MAC address${count == 1 ? '' : 'es'}.',
    meta: {'count': count, 'addresses': lines},
  );
}

// ── IBAN validator ───────────────────────────────────────────────────────

const Map<String, int> _netIbanLengths = {
  'AL': 28, 'AD': 24, 'AT': 20, 'AZ': 28, 'BH': 22, 'BY': 28, 'BE': 16,
  'BA': 20, 'BR': 29, 'BG': 22, 'CR': 22, 'HR': 21, 'CY': 28, 'CZ': 24,
  'DK': 18, 'DO': 28, 'EG': 29, 'SV': 28, 'EE': 20, 'FO': 18, 'FI': 18,
  'FR': 27, 'GE': 22, 'DE': 22, 'GI': 23, 'GB': 22, 'GR': 27, 'GL': 18,
  'GT': 28, 'HU': 28, 'IS': 26, 'IQ': 23, 'IE': 22, 'IL': 23, 'IT': 27,
  'JO': 30, 'KZ': 20, 'XK': 20, 'KW': 30, 'LV': 21, 'LB': 28, 'LI': 21,
  'LT': 20, 'LU': 20, 'MT': 31, 'MR': 27, 'MU': 30, 'MD': 24, 'MC': 27,
  'ME': 22, 'NL': 18, 'MK': 19, 'NO': 15, 'PK': 24, 'PS': 29, 'PL': 28,
  'PT': 25, 'QA': 29, 'RO': 24, 'LC': 32, 'SM': 27, 'ST': 25, 'SA': 24,
  'RS': 22, 'SC': 31, 'SK': 24, 'SI': 19, 'ES': 24, 'SD': 18, 'SE': 24,
  'CH': 21, 'TL': 23, 'TN': 24, 'TR': 26, 'UA': 29, 'AE': 23, 'VG': 24,
  'DZ': 24, 'AO': 25, 'BF': 27, 'BJ': 28, 'BI': 26, 'CM': 27, 'CV': 25,
  'TD': 27, 'CF': 27, 'KM': 27, 'CG': 27, 'CI': 28, 'DJ': 27, 'GA': 27,
  'GN': 28, 'GW': 25, 'MG': 27, 'ML': 28, 'MA': 28, 'MZ': 25, 'SN': 28,
  'TG': 28,
};

String _netIbanNumeric(String iban) {
  final sb = StringBuffer();
  for (final cp in iban.codeUnits) {
    if (cp >= 48 && cp <= 57) {
      sb.writeCharCode(cp);
    } else if (cp >= 65 && cp <= 90) {
      sb.write(cp - 55);
    }
  }
  return sb.toString();
}

bool _netMod97(String numeric) {
  var remainder = 0;
  for (var i = 0; i < numeric.length; i += 7) {
    final end = math.min(i + 7, numeric.length);
    final chunk = (remainder.toString() + numeric.substring(i, end));
    remainder = int.parse(chunk) % 97;
  }
  return remainder == 1;
}

TptResult _netIbanValidator(Map<String, dynamic> v) {
  final raw = _s(v, 'input', 'DE89370400440532013000').trim();
  final compact = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  final errors = <String>[];
  if (compact.isEmpty || !RegExp(r'^[A-Z0-9]+$').hasMatch(compact)) {
    errors.add('IBAN may only contain letters and digits.');
  }
  if (compact.length < 15 || compact.length > 34) {
    errors.add('IBAN length must be between 15 and 34 characters (got ${compact.length}).');
  }
  final country = compact.length >= 2 ? compact.substring(0, 2) : '';
  final expected = _netIbanLengths[country];
  if (expected != null && compact.length != expected) {
    errors.add('Country $country IBANs are $expected characters long (got ${compact.length}).');
  }
  if (compact.length >= 4 && !RegExp(r'^\d{2}').hasMatch(compact.substring(2, 4))) {
    errors.add('Check digits (characters 3–4) must be numeric.');
  }
  bool checksumOk = false;
  if (errors.isEmpty && compact.length >= 5) {
    final rearranged = compact.substring(4) + compact.substring(0, 4);
    checksumOk = _netMod97(_netIbanNumeric(rearranged));
    if (!checksumOk) errors.add('Mod-97 checksum failed — the IBAN is invalid.');
  }
  final valid = errors.isEmpty && checksumOk;
  final grouped = [
    for (var i = 0; i < compact.length; i += 4)
      compact.substring(i, math.min(i + 4, compact.length)),
  ].join(' ');
  final sb = StringBuffer();
  sb.writeln('IBAN VALIDATION');
  sb.writeln('─' * 56);
  sb.writeln('Input (compact): ${compact.isEmpty ? '(empty)' : compact}');
  sb.writeln('Formatted:       ${grouped.isEmpty ? '(empty)' : grouped}');
  sb.writeln('Country code:    ${country.isEmpty ? '—' : country}');
  sb.writeln('Check digits:    ${compact.length >= 4 ? compact.substring(2, 4) : '—'}');
  sb.writeln('Length:          ${compact.length} characters${expected != null ? ' (expected $expected for $country)' : ''}');
  sb.writeln('Mod-97 checksum: ${checksumOk ? 'PASS (remainder 1)' : errors.isEmpty ? '—' : 'FAIL'}');
  sb.writeln('Result:          ${valid ? 'VALID IBAN' : 'INVALID IBAN'}');
  if (errors.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Problems:');
    for (final e in errors) {
      sb.writeln('  • $e');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: valid
        ? 'IBAN $compact is valid (country $country, ${compact.length} characters).'
        : 'IBAN is invalid: ${errors.join(' ')}',
    error: valid ? null : 'Invalid IBAN.',
    meta: {
      'valid': valid,
      'country': country,
      'compact': compact,
      'formatted': grouped,
      'errors': errors,
    },
  );
}

// ── Phone formatter ──────────────────────────────────────────────────────

class _NetCountry {
  final String code;
  final String name;
  final int nsnMin;
  final int nsnMax;
  final List<int> groups;
  const _NetCountry(this.code, this.name, this.nsnMin, this.nsnMax, this.groups);
}

const Map<String, _NetCountry> _netCountries = {
  'US': _NetCountry('1', 'United States / Canada (NANP)', 10, 10, [3, 3, 4]),
  'CA': _NetCountry('1', 'Canada (NANP)', 10, 10, [3, 3, 4]),
  'GB': _NetCountry('44', 'United Kingdom', 10, 10, [2, 4, 4]),
  'BD': _NetCountry('880', 'Bangladesh', 10, 11, [4, 6]),
  'IN': _NetCountry('91', 'India', 10, 10, [5, 5]),
  'DE': _NetCountry('49', 'Germany', 10, 11, [3, 4, 4]),
  'FR': _NetCountry('33', 'France', 9, 9, [1, 2, 2, 2, 2]),
  'JP': _NetCountry('81', 'Japan', 10, 11, [2, 4, 4]),
  'AU': _NetCountry('61', 'Australia', 9, 9, [1, 3, 3, 3]),
};

_NetCountry? _netDetectCountry(String digits) {
  final sorted = _netCountries.values.toList()
    ..sort((a, b) => b.code.length.compareTo(a.code.length));
  for (final c in sorted) {
    if (digits.startsWith(c.code)) {
      final nsn = digits.substring(c.code.length);
      if (nsn.length >= c.nsnMin - 1 && nsn.length <= c.nsnMax + 1) return c;
    }
  }
  return null;
}

String _netGroupNational(String nsn, List<int> groups) {
  final parts = <String>[];
  var idx = 0;
  for (final g in groups) {
    if (idx >= nsn.length) break;
    final end = math.min(idx + g, nsn.length);
    parts.add(nsn.substring(idx, end));
    idx = end;
  }
  if (idx < nsn.length) {
    if (parts.isNotEmpty) {
      parts[parts.length - 1] = '${parts.last}${nsn.substring(idx)}';
    } else {
      parts.add(nsn.substring(idx));
    }
  }
  return parts.join(' ');
}

TptResult _netPhoneFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input', '+14155552671').trim();
  final region = _s(v, 'region', 'US').toUpperCase().clampRegion();
  if (input.isEmpty) throw ArgumentError('Enter a phone number.');
  var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
  var international = digits.startsWith('+') || digits.startsWith('00');
  digits = digits.replaceAll('+', '');
  if (digits.startsWith('00')) digits = digits.substring(2);

  _NetCountry? country;
  String nsn = digits;
  if (international) {
    country = _netDetectCountry(digits);
    if (country != null) nsn = digits.substring(country.code.length);
  } else {
    country = _netCountries[region];
    if (country != null) {
      if (nsn.startsWith('0')) nsn = nsn.substring(1);
      if (nsn.startsWith(country.code) && nsn.length > country.nsnMax) {
        nsn = nsn.substring(country.code.length);
      }
    }
  }

  final errors = <String>[];
  if (country == null) {
    if (digits.length < 7 || digits.length > 15) {
      errors.add('International numbers must be 7–15 digits (got ${digits.length}).');
    }
  } else {
    if (nsn.length < country.nsnMin || nsn.length > country.nsnMax) {
      errors.add('${country.name} national numbers are ${country.nsnMin}–${country.nsnMax} digits (got ${nsn.length}: "$nsn").');
    }
  }
  final e164 = country != null ? '+${country.code}$nsn' : '+$digits';
  final intlDisplay = country != null
      ? '+${country.code} ${_netGroupNational(nsn, country.groups)}'
      : e164;
  final nationalDisplay = country != null
      ? _netGroupNational('0$nsn', country.groups)
      : digits;
  final valid = errors.isEmpty;
  final sb = StringBuffer();
  sb.writeln('PHONE NUMBER');
  sb.writeln('─' * 56);
  sb.writeln('Input:            $input');
  if (country != null) {
    sb.writeln('Country:          ${country.name} (+${country.code})');
    sb.writeln('National number:  $nsn');
  } else {
    sb.writeln('Country:          Unknown — showing generic E.164 grouping');
  }
  sb.writeln('E.164:            $e164');
  sb.writeln('International:    $intlDisplay');
  sb.writeln('National:         $nationalDisplay');
  sb.writeln('Validity:         ${valid ? 'Plausible length for the detected country' : 'QUESTIONABLE'}');
  if (errors.isNotEmpty) {
    sb.writeln('');
    for (final e in errors) {
      sb.writeln('  • $e');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: valid ? 'Formatted as $e164 ($intlDisplay).' : 'Number looks invalid: ${errors.join(' ')}',
    meta: {
      'e164': e164,
      'international': intlDisplay,
      'national': nationalDisplay,
      'country': country?.name,
      'valid': valid,
      'errors': errors,
    },
  );
}

extension _NetRegionX on String {
  String clampRegion() {
    const allowed = {'US', 'GB', 'BD', 'IN', 'DE', 'FR', 'JP', 'AU', 'CA'};
    return allowed.contains(this) ? this : 'US';
  }
}
