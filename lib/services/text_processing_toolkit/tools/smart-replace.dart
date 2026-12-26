part of '../../text_processing_toolkit_service.dart';

/// Smart Replace — tool implementation (smart-replace).

TptResult _tptSmartReplace(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  final pairs = _tptReplacePairs(_s(v, 'pairs'));
  final regex = _b(v, 'regex');
  final ci = _b(v, 'caseInsensitive', true);
  final whole = _b(v, 'whole');
  if (pairs.isEmpty) return TptResult(output: input, detail: 'No replacement pairs supplied.');
  var total = 0;
  for (final p in pairs) {
    if (p.key.isEmpty) continue;
    late RegExp re;
    if (regex) {
      re = RegExp(p.key, caseSensitive: !ci);
    } else {
      var pat = _escapeRegExp(p.key);
      if (whole) pat = r'\b$pat\b';
      re = RegExp(pat, caseSensitive: !ci);
    }
    var n = 0;
    input = input.replaceAllMapped(re, (m) {
      n++;
      return p.value.replaceAllMapped(
          RegExp(r'\$(\d+)'), (g) => m.group(int.tryParse(g[1]!) ?? 0) ?? '');
    });
    total += n;
  }
  return TptResult(
    output: input,
    detail: 'Applied ${pairs.length} pair${pairs.length == 1 ? '' : 's'}, $total replacement${total == 1 ? '' : 's'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSmartReplace() => [
        _mult('input', 'Input', def: 'The cat sat on the mat.'),
        _mult('pairs', 'Replacement pairs (find => replace)',
            def: 'cat => dog\nthe => a', rows: 4),
        _bool('regex', 'Regular expressions'),
        _bool('caseInsensitive', 'Ignore case', def: true),
        _bool('whole', 'Whole words only'),
      ];
