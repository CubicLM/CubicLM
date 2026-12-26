part of '../../text_processing_toolkit_service.dart';

/// JWT Decoder — tool implementation (jwt-decoder).

dynamic _tptJwtDecodePart(String part) {
  final decoded = _base64UrlDecode(part);
  return jsonDecode(decoded);
}

TptResult _tptJwtDecoder(Map<String, dynamic> v) {
  final token = _s(v, 'input').trim();
  final parts = token.split('.');
  if (parts.length < 2) {
    throw ArgumentError('Invalid JWT: expected at least 2 dot-separated segments.');
  }
  final header = _tptJwtDecodePart(parts[0]);
  final payload = _tptJwtDecodePart(parts[1]);
  final signature = parts.length >= 3 ? parts[2] : '';
  final sb = StringBuffer();
  sb.writeln('HEADER');
  sb.writeln(const JsonEncoder.withIndent('  ').convert(header));
  sb.writeln('');
  sb.writeln('PAYLOAD');
  sb.writeln(const JsonEncoder.withIndent('  ').convert(payload));
  sb.writeln('');
  sb.writeln('SIGNATURE');
  sb.writeln(signature.isEmpty ? '(none)' : signature);
  var note = 'JWT decoded (signature not verified).';
  if (payload is Map) {
    final exp = payload['exp'];
    if (exp is num) {
      final dt = DateTime.fromMillisecondsSinceEpoch(exp.round() * 1000, isUtc: true);
      final expired = dt.isBefore(DateTime.now().toUtc());
      sb.writeln('');
      sb.writeln('Expires: ${dt.toIso8601String()} (${expired ? 'expired' : 'valid'})');
      note = 'JWT decoded; token is ${expired ? 'expired' : 'not yet expired'} (signature not verified).';
    }
  }
  return TptResult(output: sb.toString().trimRight(), detail: note);
}

// ── Morse / NATO / Shavian ─────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsJwtDecoder() => [
        _mult('input', 'JWT token',
            def:
                'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c'),
      ];
