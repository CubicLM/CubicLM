part of '../../text_processing_toolkit_service.dart';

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

extension _NetRegionX on String {
  String clampRegion() {
    const allowed = {'US', 'GB', 'BD', 'IN', 'DE', 'FR', 'JP', 'AU', 'CA'};
    return allowed.contains(this) ? this : 'US';
  }
}
