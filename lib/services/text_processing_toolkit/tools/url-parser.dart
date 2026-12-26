part of '../../text_processing_toolkit_service.dart';

/// URL Parser — tool implementation (url-parser).

TptResult _tptUrlParser(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter a URL.');
  var u = Uri.tryParse(raw);
  if (u == null || !u.hasScheme) {
    final withScheme = Uri.tryParse('https://$raw');
    if (withScheme == null) throw ArgumentError('Invalid URL.');
    u = withScheme;
  }
  final params = u.queryParametersAll;
  final sb = StringBuffer();
  sb.writeln('URL:          $raw');
  sb.writeln('Scheme:       ${u.scheme.isEmpty ? '(none)' : u.scheme}');
  sb.writeln('Protocol:     ${u.scheme.isEmpty ? '(none)' : '${u.scheme}:'}');
  sb.writeln('Host:         ${u.host.isEmpty ? '(none)' : u.host}');
  sb.writeln('Hostname:     ${u.host.isEmpty ? '(none)' : u.host}');
  sb.writeln('Port:         ${u.hasPort ? u.port : '(default)'}');
  if (u.userInfo.isNotEmpty) {
    final parts = u.userInfo.split(':');
    sb.writeln('Username:     ${Uri.decodeComponent(parts.first)}');
    sb.writeln('Password:     ${parts.length > 1 ? Uri.decodeComponent(parts.sublist(1).join(':')) : '(none)'}');
  } else {
    sb.writeln('Username:     (none)');
    sb.writeln('Password:     (none)');
  }
  sb.writeln('Path:         ${u.path.isEmpty ? '/' : u.path}');
  sb.writeln('Path segments: ${u.pathSegments.where((s) => s.isNotEmpty).join(' / ')}');
  sb.writeln('Query:        ${u.hasQuery ? u.query : '(none)'}');
  if (u.hasQuery && params.isNotEmpty) {
    sb.writeln('Query params:');
    for (final e in params.entries) {
      for (final val in e.value) {
        sb.writeln('  ${Uri.decodeQueryComponent(e.key)} = $val');
      }
    }
  }
  sb.writeln('Fragment:     ${u.fragment.isEmpty ? '(none)' : u.fragment}');
  final origin = u.hasScheme && u.host.isNotEmpty
      ? '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}'
      : '';
  sb.writeln('Origin:       ${origin.isEmpty ? '(none)' : origin}');
  final defaultPort = (u.scheme == 'http' && u.port == 80) || (u.scheme == 'https' && u.port == 443);
  sb.writeln('Default port is explicit: ${u.hasPort && !defaultPort ? 'yes' : 'no'}');
  return TptResult(output: sb.toString().trimRight(), detail: 'URL parsed.');
}

// ── UUID generator ─────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsUrlParser() => [
        _mult('input', 'URL',
            def:
                'https://user:pass@example.com:8443/path/to/page?q=tpt&lang=en#section',
            rows: 3),
      ];
