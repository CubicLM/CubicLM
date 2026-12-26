part of '../../text_processing_toolkit_service.dart';

/// MAC Address Lookup — tool implementation (mac-lookup).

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
  // Modified EUI-64 interface identifier + link-local IPv6 (fe80::/10).
  final iidBytes = [mac[0] ^ 0x02, mac[1], mac[2], 0xFF, 0xFE, mac[3], mac[4], mac[5]];
  final iidGroups = [
    for (var i = 0; i < 8; i += 2)
      ((iidBytes[i] << 8) | iidBytes[i + 1]).toRadixString(16).padLeft(4, '0'),
  ];
  final linkLocal = 'fe80::${iidGroups.join(':')}';
  sb.writeln('EUI-64 IID  : ${iidGroups.join(':')}');
  sb.writeln('Link-local  : $linkLocal');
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
    meta: {'oui': ouiKey, 'vendor': vendor, 'linkLocal': linkLocal},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsMacLookup() => [
        _txt('mac', 'MAC address', def: '20:37:06:12:34:56'),
      ];
