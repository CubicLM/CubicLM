part of '../../text_processing_toolkit_service.dart';

/// YAML ↔ TOML — tool implementation (yaml-toml).

TptResult _tptYamlTomlTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'y2t');
  if (input.trim().isEmpty) throw ArgumentError('Enter YAML or TOML input.');
  if (mode == 't2y') {
    final parsed = _tptTomlParse(input);
    final out = _tptYamlEncode(parsed, 0, 2, false);
    return TptResult(output: out, detail: 'Converted TOML to YAML.');
  }
  final plain = _tptYamlPlain(loadYaml(input));
  if (plain is! Map) {
    throw ArgumentError('YAML root must be a mapping to convert to TOML.');
  }
  final out = _tptTomlEncode(plain);
  return TptResult(output: out, detail: 'Converted YAML to TOML.');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsYamlToml() => [
        _mult('input', 'Input', def: 'foo: bar\nlist:\n  name: item\n  price: 42'),
        _choice('mode', 'Mode', 'y2t|t2y', def: 'y2t'),
      ];
