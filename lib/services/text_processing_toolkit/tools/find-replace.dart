part of '../../text_processing_toolkit_service.dart';

/// Find & Replace — tool implementation (find-replace).

TptResult _tptFindReplace(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final find = _s(v, 'find');
  final replace = _s(v, 'replace');
  if (find.isEmpty) return TptResult(output: input, detail: 'Enter text to find.');
  final useRegex = _b(v, 'regex');
  final ci = _b(v, 'ci');
  final whole = _b(v, 'whole');
  late RegExp re;
  if (useRegex) {
    re = RegExp(find, caseSensitive: !ci);
  } else {
    var pat = _escapeRegExp(find);
    if (whole) pat = r'\b$pat\b';
    re = RegExp(pat, caseSensitive: !ci);
  }
  var count = 0;
  final out = input.replaceAllMapped(re, (m) {
    count++;
    return replace.replaceAllMapped(
        RegExp(r'\$(\d+)'), (g) => m.group(int.tryParse(g[1]!) ?? 0) ?? '');
  });
  return TptResult(
    output: out,
    detail: 'Replaced $count match${count == 1 ? '' : 'es'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsFindReplace() => [
        _mult('input', 'Input', def: 'foo bar foo baz'),
        _txt('find', 'Find', def: 'foo'),
        _txt('replace', 'Replace with', def: 'qux'),
        _bool('regex', 'Regular expression'),
        _bool('ci', 'Ignore case'),
        _bool('whole', 'Whole words only'),
      ];
