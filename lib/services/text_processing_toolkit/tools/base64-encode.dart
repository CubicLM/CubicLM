part of '../../text_processing_toolkit_service.dart';

/// Base64 Encode/Decode — tool implementation (base64-encode).

String _tptBase64UrlSafeEncode(String s) {
  final normal = base64.encode(_textBytes(s));
  return normal.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
}

TptResult _tptBase64Tool(Map<String, dynamic> v) {
  final text = _s(v, 'textInput');
  final b64 = _s(v, 'base64Input');
  final encUrl = _b(v, 'encodeUrlSafe');
  final decUrl = _b(v, 'decodeUrlSafe');
  final sb = StringBuffer();
  String encoded = '';
  var ok = true;
  if (text.isNotEmpty) {
    encoded = encUrl ? _tptBase64UrlSafeEncode(text) : base64.encode(_textBytes(text));
    sb.writeln('ENCODED');
    sb.writeln(encoded);
  }
  String decoded = '';
  if (b64.trim().isNotEmpty) {
    try {
      var s = b64.trim();
      if (decUrl) {
        s = s.replaceAll('-', '+').replaceAll('_', '/');
      }
      s = s.replaceAll(RegExp(r'\s+'), '');
      while (s.length % 4 != 0) {
        s += '=';
      }
      decoded = utf8.decode(base64.decode(s));
      if (sb.isNotEmpty) sb.writeln('');
      sb.writeln('DECODED');
      sb.writeln(decoded);
    } catch (_) {
      ok = false;
      if (sb.isNotEmpty) sb.writeln('');
      sb.writeln('DECODED');
      sb.writeln('[error] Invalid base64 string');
    }
  }
  if (sb.isEmpty) {
    return const TptResult(output: '', detail: 'Enter text to encode or Base64 to decode.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: ok ? 'Base64 conversion complete.' : 'Encoded text; decoding failed for the Base64 input.',
    error: ok ? null : 'Invalid base64 string',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsBase64Encode() => [
        _mult('textInput', 'Text to encode', def: 'Hello CubicLM'),
        _bool('encodeUrlSafe', 'URL-safe Base64'),
        _mult('base64Input', 'Base64 to decode', def: 'SGVsbG8gQ3ViaWNMTQ=='),
        _bool('decodeUrlSafe', 'URL-safe input'),
      ];
