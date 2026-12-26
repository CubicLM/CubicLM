part of '../../text_processing_toolkit_service.dart';

/// UUID Generator — tool implementation (uuid-generator).

const Map<String, String> _tptUuidNamespace = {
  'DNS': '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
  'URL': '6ba7b811-9dad-11d1-80b4-00c04fd430c8',
  'OID': '6ba7b812-9dad-11d1-80b4-00c04fd430c8',
  'X500': '6ba7b814-9dad-11d1-80b4-00c04fd430c8',
};

Uint8List _tptUuidBytes(String uuid) {
  final hex = uuid.replaceAll('-', '');
  return _hexToBytes(hex);
}

String _tptUuidFormat(Uint8List b) {
  final hex = _bytesToHex(b);
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
}

Uint8List _tptUuidV4() {
  final b = _randomBytes(16);
  b[6] = (b[6] & 0x0F) | 0x40;
  b[8] = (b[8] & 0x3F) | 0x80;
  return b;
}

Uint8List _tptUuidV1() {
  // 100-ns intervals since 1582-10-15.
  final unix100ns = DateTime.now().toUtc().microsecondsSinceEpoch * 10;
  const uuidEpoch = 122192928000000000;
  final ts = BigInt.from(unix100ns) + BigInt.from(uuidEpoch);
  final timeLow = ts & BigInt.from(0xFFFFFFFF);
  final timeMid = (ts >> 32) & BigInt.from(0xFFFF);
  final timeHi = ((ts >> 48) & BigInt.from(0x0FFF)) | BigInt.from(0x1000);
  final clockSeq = _secureRandom.nextInt(0x4000) | 0x8000;
  final node = _randomBytes(6);
  node[0] = (node[0] & 0x01) | 0x01; // multicast bit for random node
  final b = Uint8List(16);
  b[0] = ((timeLow >> 24) & BigInt.from(0xFF)).toInt();
  b[1] = ((timeLow >> 16) & BigInt.from(0xFF)).toInt();
  b[2] = ((timeLow >> 8) & BigInt.from(0xFF)).toInt();
  b[3] = (timeLow & BigInt.from(0xFF)).toInt();
  b[4] = ((timeMid >> 8) & BigInt.from(0xFF)).toInt();
  b[5] = (timeMid & BigInt.from(0xFF)).toInt();
  b[6] = ((timeHi >> 8) & BigInt.from(0xFF)).toInt();
  b[7] = (timeHi & BigInt.from(0xFF)).toInt();
  b[8] = (clockSeq >> 8) & 0xFF;
  b[9] = clockSeq & 0xFF;
  b.setRange(10, 16, node);
  return b;
}

Uint8List _tptUuidV3V5(int version, Uint8List ns, List<int> name) {
  final input = Uint8List(ns.length + name.length)
    ..setRange(0, ns.length, ns)
    ..setRange(ns.length, ns.length + name.length, name);
  final digest = version == 3
      ? crypto.md5.convert(input).bytes
      : crypto.sha1.convert(input).bytes;
  final b = Uint8List(16)..setRange(0, 16, digest.sublist(0, 16));
  b[6] = (b[6] & 0x0F) | (version << 4);
  b[8] = (b[8] & 0x3F) | 0x80;
  return b;
}

TptResult _tptUuidGenerator(Map<String, dynamic> v) {
  final version = _s(v, 'version', 'v4');
  final count = _i(v, 'count', 1).clamp(1, 100);
  final nsName = _s(v, 'namespace', 'URL');
  final name = _s(v, 'name', 'example.com');
  final nsUuid = _tptUuidNamespace[nsName] ?? _tptUuidNamespace['URL']!;
  final out = <String>[];
  for (var i = 0; i < count; i++) {
    if (version == 'NIL') {
      out.add('00000000-0000-0000-0000-000000000000');
    } else if (version == 'v1') {
      out.add(_tptUuidFormat(_tptUuidV1()));
    } else if (version == 'v3' || version == 'v5') {
      out.add(_tptUuidFormat(_tptUuidV3V5(version == 'v3' ? 3 : 5, _tptUuidBytes(nsUuid), utf8.encode(name))));
    } else {
      out.add(_tptUuidFormat(_tptUuidV4()));
    }
  }
  final detail = version == 'v3' || version == 'v5'
      ? '$count ${version.toUpperCase()} UUID${count == 1 ? '' : 's'} (namespace $nsName, name "$name").'
      : '$count ${version.toUpperCase()} UUID${count == 1 ? '' : 's'} generated.';
  return TptResult(output: out.join('\n'), detail: detail);
}

// ── Color converter ────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsUuidGenerator() => [
        _choice('version', 'Version', 'v4|v1|v3|v5|NIL', def: 'v4'),
        _num('count', 'Count', def: 1, min: 1, max: 100),
        _choice('namespace', 'Namespace (v3/v5)', 'URL|DNS|OID|X500',
            def: 'URL'),
        _txt('name', 'Name (v3/v5)', def: 'example.com'),
      ];
