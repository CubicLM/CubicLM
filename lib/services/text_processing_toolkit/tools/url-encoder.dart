part of '../../text_processing_toolkit_service.dart';

/// URL Encoder/Decoder — tool implementation (url-encoder).

TptResult _tptUrlEncoder(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'enc');
  if (mode == 'dec') {
    String out;
    try {
      out = Uri.decodeComponent(input);
    } on ArgumentError catch (e) {
      throw ArgumentError('Invalid URL encoding: ${e.message}');
    }
    return TptResult(output: out, detail: 'URL-decoded ${input.length} characters.');
  }
  return TptResult(
    output: Uri.encodeComponent(input),
    detail: 'URL-encoded ${input.length} characters.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsUrlEncoder() => [
        _mult('input', 'Input', def: 'https://example.com/search?q=hello world&lang=en'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
