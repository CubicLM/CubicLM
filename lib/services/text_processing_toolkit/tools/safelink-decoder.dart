part of '../../text_processing_toolkit_service.dart';

/// Outlook Safelink decoder — tool implementation (safelink-decoder).

TptResult _tptSafelinkDecoder(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  if (raw.isEmpty) throw ArgumentError('Enter an Outlook SafeLink URL.');
  Uri uri;
  try {
    uri = Uri.parse(raw);
  } catch (_) {
    throw ArgumentError('Invalid URL.');
  }
  final host = uri.host.toLowerCase();
  if (!host.endsWith('.safelinks.protection.outlook.com') &&
      host != 'safelinks.protection.outlook.com') {
    throw ArgumentError('Invalid SafeLink URL: host must be *.safelinks.protection.outlook.com.');
  }
  final params = uri.queryParameters;
  var decoded = params['url'];
  if (decoded == null || decoded.isEmpty) {
    throw ArgumentError('No "url" parameter found in the SafeLink URL.');
  }
  var guard = 0;
  while (guard < 3 && RegExp(r'^https?%3A', caseSensitive: false).hasMatch(decoded!)) {
    decoded = Uri.decodeComponent(decoded);
    guard++;
  }
  final data = params['data'];
  final reserved = params['reserved'];
  final sb = StringBuffer();
  sb.writeln('DECODED URL');
  sb.writeln(decoded);
  sb.writeln('');
  if (data != null && data.isNotEmpty) {
    final dataParts = data.split('|');
    sb.writeln('Metadata (data param):');
    sb.writeln('  Sender / recipient info: ${dataParts.length > 2 ? dataParts[2] : data}');
  }
  if (reserved != null) sb.writeln('Reserved: $reserved');
  final decodedUrl = decoded ?? '';
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(decodedUrl)) {
    sb.writeln('');
    sb.writeln('Warning: decoded value does not look like an http(s) URL.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'SafeLink decoded to ${Uri.tryParse(decodedUrl)?.host ?? decodedUrl}.',
    meta: {
      'decoded': decoded,
      if (data != null) 'data': data,
      if (reserved != null) 'reserved': reserved,
    },
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSafelinkDecoder() => [
        _mult('input', 'Outlook SafeLink URL',
            def:
                'https://nam12.safelinks.protection.outlook.com/?url=https%3A%2F%2Fexample.com%2Fpage%3Fa%3D1&data=05%7C01%7Cuser%40example.com%7Cabc&reserved=0',
            rows: 3),
      ];
