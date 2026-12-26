part of '../../text_processing_toolkit_service.dart';

/// ULID Generator — tool implementation (ulid-generator).

const String _secCrockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

String _secEncodeCrockford(BigInt value, int len) {
  final chars = List.filled(len, '0');
  var v = value;
  final base = BigInt.from(32);
  for (var i = len - 1; i >= 0; i--) {
    chars[i] = _secCrockford[(v % base).toInt()];
    v ~/= base;
  }
  return chars.join();
}

TptResult _secUlid(Map<String, dynamic> v) {
  final count = _i(v, 'count', 3).clamp(1, 100);
  final format = _s(v, 'format', 'raw');
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final ulids = <String>[];
  for (var i = 0; i < count; i++) {
    final timePart = _secEncodeCrockford(BigInt.from(nowMs), 10);
    var rand = BigInt.zero;
    for (final b in _randomBytes(10)) {
      rand = (rand << 8) | BigInt.from(b);
    }
    final randPart = _secEncodeCrockford(rand, 16);
    ulids.add('$timePart$randPart');
  }
  String out;
  if (format == 'json') {
    out = const JsonEncoder.withIndent('  ').convert(ulids);
  } else {
    out = ulids.join('\n');
  }
  return TptResult(
    output: out,
    detail: 'Generated $count ULID${count == 1 ? '' : 's'}.',
    meta: {'ulids': ulids, 'count': count},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsUlidGenerator() => [
        _num('count', 'Count', def: 3, min: 1, max: 100),
        _choice('format', 'Format', 'raw|json|upper', def: 'raw'),
      ];
