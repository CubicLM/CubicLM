part of '../../text_processing_toolkit_service.dart';

/// Sort Lines — tool implementation (sort-lines).

TptResult _tptSortLines(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'asc');
  final ci = _b(v, 'ci', true);
  final lines = input.split('\n');
  final sorted = _tptSortStrings(lines, mode, ci: ci);
  return TptResult(
    output: sorted.join('\n'),
    detail: 'Sorted ${sorted.length} lines by $mode.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSortLines() => [
        _mult('input', 'Input', def: 'banana\nApple\ncherry\n10\n2'),
        _choice('mode', 'Sort mode',
            'asc|desc|len-asc|len-desc|num-asc|num-desc|natural|natural-desc|shuffle'),
        _bool('ci', 'Case insensitive', def: true),
      ];
