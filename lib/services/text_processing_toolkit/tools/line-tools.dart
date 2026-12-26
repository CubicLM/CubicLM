part of '../../text_processing_toolkit_service.dart';

/// Line Tools — tool implementation (line-tools).

TptResult _tptLineTools(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'sort');
  final ci = _b(v, 'ci', true);
  final skipEmpty = _b(v, 'skipEmpty', true);
  final lines = input.split('\n').where((l) => !skipEmpty || l.trim().isNotEmpty).toList();
  if (mode == 'sort') {
    final sortMode = _s(v, 'sortMode', 'asc');
    final sorted = _tptSortStrings(lines, sortMode, ci: ci);
    return TptResult(output: sorted.join('\n'), detail: 'Sorted ${sorted.length} lines ($sortMode).');
  }
  if (mode == 'merge') {
    final sep = _s(v, 'sep', ', ').replaceAll(r'\n', '\n').replaceAll(r'\t', '\t');
    final trimmed = lines.map((l) => l.trim()).where((l) => !skipEmpty || l.isNotEmpty).toList();
    return TptResult(
      output: trimmed.join(sep),
      detail: 'Merged ${trimmed.length} lines using "$sep".',
    );
  }
  // split
  final delim = _s(v, 'delim', ',');
  final regex = _b(v, 'regex');
  final List<String> parts;
  if (delim.isEmpty) {
    parts = input.split('');
  } else if (regex) {
    parts = input.split(RegExp(delim));
  } else {
    parts = input.split(delim);
  }
  final cleaned = skipEmpty ? parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList() : parts;
  return TptResult(
    output: cleaned.join('\n'),
    detail: 'Split into ${cleaned.length} item${cleaned.length == 1 ? '' : 's'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsLineTools() => [
        _mult('input', 'Input', def: 'banana\nApple\ncherry'),
        _choice('mode', 'Action', 'sort|merge|split'),
        _choice('sortMode', 'Sort order',
            'asc|desc|len-asc|len-desc|num-asc|num-desc|shuffle'),
        _bool('ci', 'Case insensitive', def: true),
        _txt('sep', 'Merge separator', def: ', '),
        _bool('skipEmpty', 'Skip empty', def: true),
        _txt('delim', 'Split delimiter', def: ','),
        _bool('regex', 'Split delimiter is regex'),
      ];
