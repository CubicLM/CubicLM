part of '../../text_processing_toolkit_service.dart';

/// HMAC Generator — tool implementation (hmac-generator).

TptResult _secHmac(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final secret = _s(v, 'secret', 'secret');
  final algo = _s(v, 'algo', 'SHA256');
  final encoding = _s(v, 'encoding', 'Hex');
  final mac = _secHmacBytes(algo, utf8.encode(secret), utf8.encode(text));
  final out = encoding == 'Base64'
      ? base64.encode(mac)
      : _bytesToHex(mac);
  return TptResult(
    output: out,
    detail: 'HMAC-$algo (${encoding == 'Base64' ? 'Base64' : 'hex'}) over ${utf8.encode(text).length} bytes.',
    meta: {'hmac': out, 'algo': algo},
  );
}

// ── RSA key generation ───────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsHmacGenerator() => [
        _txt('text', 'Message', def: 'The quick brown fox jumps over the lazy dog'),
        _txt('secret', 'Secret key', def: 'secret'),
        _choice('algo', 'Algorithm', 'SHA1|SHA256|SHA384|SHA512', def: 'SHA256'),
        _choice('encoding', 'Output encoding', 'Hex|Base64', def: 'Hex'),
      ];
