part of '../../text_processing_toolkit_service.dart';

/// Basic Auth Generator — tool implementation (basic-auth).

TptResult _secBasicAuth(Map<String, dynamic> v) {
  final username = _s(v, 'username', 'admin');
  final password = _s(v, 'password', 'secret');
  final header = base64.encode(utf8.encode('$username:$password'));
  return TptResult(
    output: 'Authorization: Basic $header\n\ncurl example:\ncurl -u "$username:$password" -H "Authorization: Basic $header" https://example.com/',
    detail: 'Basic authentication header generated.',
    meta: {'header': header},
  );
}

// ── PDF signature checker ────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsBasicAuth() => [
        _txt('username', 'Username', def: 'admin'),
        _txt('password', 'Password', def: 'secret'),
      ];
