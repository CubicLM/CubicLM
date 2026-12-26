part of '../../text_processing_toolkit_service.dart';

/// Prefix / Suffix — tool implementation (prefix-suffix).

TptResult _tptPrefixSuffix(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final prefix = _s(v, 'prefix');
  final suffix = _s(v, 'suffix');
  final skipEmpty = _b(v, 'skipEmpty', true);
  final lines = input.split('\n');
  final out = lines
      .map((l) => skipEmpty && l.trim().isEmpty ? l : '$prefix$l$suffix')
      .toList();
  return TptResult(
    output: out.join('\n'),
    detail: 'Added prefix/suffix to ${out.length} lines.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPrefixSuffix() => [
        _mult('input', 'Input', def: 'alpha\nbeta\ngamma'),
        _txt('prefix', 'Prefix', def: '- '),
        _txt('suffix', 'Suffix'),
        _bool('skipEmpty', 'Skip empty lines', def: true),
      ];
