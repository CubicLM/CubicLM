part of '../../text_processing_toolkit_service.dart';

/// MAC Generator — tool implementation (mac-generator).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsMacGenerator() => [
        _num('count', 'Count', def: 5, min: 1, max: 100),
        _txt('prefix', 'OUI prefix (optional)', def: '64:16:7F'),
        _bool('upper', 'Uppercase', def: true),
        _choice('separator', 'Separator', ':|-|.|none', def: ':'),
      ];
