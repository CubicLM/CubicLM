part of '../../text_processing_toolkit_service.dart';

/// Regex Cheatsheet — tool implementation (regex-cheatsheet).

const List<List<String>> _regexSheetRows = [
  ['.', 'Any single character (except newline by default)'],
  [r'\d', 'Any digit 0–9'],
  [r'\D', 'Any non-digit'],
  [r'\w', 'Word character: letter, digit or underscore'],
  [r'\W', 'Any non-word character'],
  [r'\s', 'Whitespace (space, tab, newline)'],
  [r'\S', 'Any non-whitespace character'],
  ['^', 'Start of string / line (with multiline)'],
  [r'$', 'End of string / line (with multiline)'],
  [r'\b', 'Word boundary'],
  [r'\B', 'Not a word boundary'],
  ['a*', 'Zero or more a (greedy)'],
  ['a+', 'One or more a (greedy)'],
  ['a?', 'Zero or one a'],
  ['a{3}', 'Exactly three a'],
  ['a{2,5}', 'Two to five a'],
  ['a{2,}', 'Two or more a'],
  ['a*?', 'Lazy (non-greedy) quantifier'],
  ['[abc]', 'Any one of a, b or c'],
  ['[^abc]', 'Any character except a, b, c'],
  ['[a-z]', 'Any character in range a–z'],
  ['(abc)', 'Capturing group (numbered)'],
  ['(?:abc)', 'Non-capturing group'],
  ['(?<name>abc)', 'Named capturing group'],
  [r'(?=abc)', 'Positive lookahead'],
  [r'(?!abc)', 'Negative lookahead'],
  [r'(?<=abc)', 'Positive lookbehind'],
  [r'(?<!abc)', 'Negative lookbehind'],
  ['a|b', 'Alternation: a or b'],
  [r'\1', 'Backreference to group 1'],
  ['i', 'Flag: case-insensitive'],
  ['m', 'Flag: multiline (anchors match per line)'],
  ['s', 'Flag: dotAll (. matches newlines)'],
  ['g', 'Flag: global (all matches)'],
  ['u', 'Flag: Unicode matching'],
  ['(?i)abc', 'Inline case-insensitive flag'],
];

TptResult _tptRegexCheatsheet(Map<String, dynamic> v) {
  final q = _s(v, 'search').trim().toLowerCase();
  final rows = _regexSheetRows
      .where((r) => q.isEmpty || r[0].toLowerCase().contains(q) || r[1].toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('REGEX CHEATSHEET (${rows.length} entries)');
  sb.writeln('────────────────────────────────────────────');
  for (final r in rows) {
    sb.writeln('${r[0].padRight(16)} ${r[1]}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} regex token${rows.length == 1 ? '' : 's'} listed.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsRegexCheatsheet() => [
        _txt('search', 'Search syntax', def: ''),
      ];
