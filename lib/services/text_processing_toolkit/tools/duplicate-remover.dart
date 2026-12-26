part of '../../text_processing_toolkit_service.dart';

/// Duplicate Remover — tool implementation (duplicate-remover).

TptResult _tptDuplicateRemover(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'lines');
  final ci = _b(v, 'ci', true);
  final trim = _b(v, 'trim', true);
  final keepBlank = _b(v, 'keepBlank');
  String keyOf(String s) {
    var x = trim ? s.trim() : s;
    if (ci) x = x.toLowerCase();
    return x;
  }

  if (mode == 'words') {
    final matches = RegExp(r'\S+').allMatches(input).toList();
    final seen = <String>{};
    final kept = <String>[];
    for (final m in matches) {
      final word = m[0]!;
      if (seen.add(keyOf(word))) kept.add(word);
    }
    return TptResult(
      output: kept.join(' '),
      detail: 'Removed ${matches.length - kept.length} duplicate word(s).',
    );
  }
  final seen = <String>{};
  final kept = <String>[];
  var removed = 0;
  for (final line in input.split('\n')) {
    if (line.trim().isEmpty) {
      if (keepBlank) kept.add(line);
      continue;
    }
    if (seen.add(keyOf(line))) {
      kept.add(line);
    } else {
      removed++;
    }
  }
  return TptResult(
    output: kept.join('\n'),
    detail: 'Removed $removed duplicate line${removed == 1 ? '' : 's'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsDuplicateRemover() => [
        _mult('input', 'Input', def: 'apple\nbanana\nApple\ncherry\nbanana'),
        _choice('mode', 'Mode', 'lines|words'),
        _bool('ci', 'Case insensitive', def: true),
        _bool('trim', 'Trim items', def: true),
        _bool('keepBlank', 'Keep blank lines'),
      ];
