part of '../../text_processing_toolkit_service.dart';

/// Hash Generator — tool implementation (hash-generator).

TptResult _tptHashGenerator(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final encoding = _s(v, 'encoding', 'Hex');
  final bytes = utf8.encode(input);
  String enc(List<int> b) => encoding == 'Base64'
      ? base64.encode(b)
      : b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  final results = <String, List<int>>{
    'MD5': crypto.md5.convert(bytes).bytes,
    'SHA1': crypto.sha1.convert(bytes).bytes,
    'SHA224': _tptPointyDigest(pc.SHA224Digest(), bytes),
    'SHA256': crypto.sha256.convert(bytes).bytes,
    'SHA384': _tptPointyDigest(pc.SHA384Digest(), bytes),
    'SHA512': _tptPointyDigest(pc.SHA512Digest(), bytes),
    'SHA3': _tptPointyDigest(pc.SHA3Digest(512), bytes),
    'RIPEMD160': _tptPointyDigest(pc.RIPEMD160Digest(), bytes),
  };
  final sb = StringBuffer();
  for (final e in results.entries) {
    sb.writeln('${e.key}:');
    sb.writeln('  ${enc(e.value)}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '8 hashes generated (${encoding.toLowerCase()} encoding).',
    meta: {for (final e in results.entries) e.key: enc(e.value)},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsHashGenerator() => [
        _mult('input', 'Input text', def: 'Hello CubicLM'),
        _choice('encoding', 'Output encoding', 'Hex|Base64', def: 'Hex'),
      ];
