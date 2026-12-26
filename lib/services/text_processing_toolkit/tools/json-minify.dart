part of '../../text_processing_toolkit_service.dart';

/// JSON Minify — tool implementation (json-minify).

TptResult _tptJsonMinifyTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final parsed = _jsonDecodeOrThrow(input, 'JSON');
  final out = jsonEncode(parsed);
  return TptResult(
    output: out,
    detail: 'JSON minified.${_tptJsonBytesNote(input, out)}',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsJsonMinify() => [
        _mult('input', 'JSON input',
            def: '{\n  "hello": "world",\n  "foo": "bar"\n}'),
      ];
