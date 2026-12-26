part of '../../text_processing_toolkit_service.dart';

/// TOML Converter — tool implementation (toml-converter).

TptResult _tptTomlConverterTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'j2t');
  if (input.trim().isEmpty) throw ArgumentError('Enter TOML or JSON input.');
  if (mode == 't2j') {
    final parsed = _tptTomlParse(input);
    return TptResult(
      output: const JsonEncoder.withIndent('  ').convert(parsed),
      detail: 'Converted TOML to JSON.',
    );
  }
  final decoded = _jsonDecodeOrThrow(input, 'JSON');
  if (decoded is! Map) {
    throw ArgumentError('TOML requires a JSON object at the root.');
  }
  final out = _tptTomlEncode(decoded);
  return TptResult(
    output: out,
    detail: 'Converted JSON to TOML (${decoded.length} top-level key${decoded.length == 1 ? '' : 's'}).',
  );
}

// ── Text ↔ binary / Unicode ──────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsTomlConverter() => [
        _mult('input', 'Input',
            def: '{"title":"TOML Example","owner":{"name":"Tom","age":30}}'),
        _choice('mode', 'Mode', 'j2t|t2j', def: 'j2t'),
      ];
