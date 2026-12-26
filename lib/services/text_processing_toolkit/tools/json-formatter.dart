part of '../../text_processing_toolkit_service.dart';

/// JSON Formatter — tool implementation (json-formatter).

TptResult _tptJsonFormatterTool(Map<String, dynamic> v) {
  final parsed = _jsonDecodeOrThrow(_s(v, 'input'), 'JSON');
  final mode = _s(v, 'mode', 'pretty');
  final sorted = _b(v, 'sortKeys', true) ? _tptSortJson(parsed) : parsed;
  final indent = _i(v, 'indent', 2).clamp(0, 8);
  final out = mode == 'minify'
      ? jsonEncode(sorted)
      : (indent == 0
          ? const JsonEncoder.withIndent('').convert(sorted)
          : JsonEncoder.withIndent(' ' * indent).convert(sorted));
  return TptResult(
    output: out,
    detail: mode == 'minify' ? 'JSON minified.' : 'JSON formatted with $indent-space indent.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsJsonFormatter() => [
        _mult('input', 'JSON input',
            def: '{"hello":"world","foo":"bar","count":3}'),
        _num('indent', 'Indent size', def: 2, min: 0, max: 8),
        _choice('mode', 'Mode', 'pretty|minify', def: 'pretty'),
        _bool('sortKeys', 'Sort object keys', def: true),
      ];
