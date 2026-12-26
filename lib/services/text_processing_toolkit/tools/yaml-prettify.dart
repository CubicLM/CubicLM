part of '../../text_processing_toolkit_service.dart';

/// YAML Prettify — tool implementation (yaml-prettify).

TptResult _tptYamlPrettify(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final loaded = loadYaml(input);
  final plain = _tptYamlPlain(loaded);
  final indent = _i(v, 'indentSize', 2).clamp(1, 8);
  final sortKeys = _b(v, 'sortKeys');
  final out = _tptYamlEncode(plain, 0, indent, sortKeys);
  return TptResult(
    output: out,
    detail: 'YAML pretty-printed with $indent-space indent${sortKeys ? ' (sorted keys)' : ''}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsYamlPrettify() => [
        _mult('input', 'YAML input',
            def: 'foo: bar\nlist:\n  name: item\n  price: 42\n'),
        _num('indentSize', 'Indent size', def: 2, min: 1, max: 8),
        _bool('sortKeys', 'Sort keys', def: false),
      ];
