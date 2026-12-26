part of '../../text_processing_toolkit_service.dart';

/// Regex Playground — tool implementation (regex-playground).

TptResult _tptRegexPlayground(Map<String, dynamic> v) {
  final pattern = _s(v, 'pattern');
  final flags = _s(v, 'flags', 'g');
  final text = _s(v, 'text');
  final replacement = _s(v, 'replacement');
  if (pattern.isEmpty) throw ArgumentError('Enter a regular expression.');
  if (pattern.length > 2000) {
    throw ArgumentError('Pattern is too long (max 2000 characters).');
  }
  if (text.length > 100000) {
    throw ArgumentError(
        'Test text is too large (max 100,000 characters) — long inputs with complex patterns can hang the regex engine.');
  }
  late RegExp re;
  try {
    re = RegExp(
      pattern,
      caseSensitive: !flags.contains('i'),
      multiLine: flags.contains('m'),
      dotAll: flags.contains('s'),
      unicode: flags.contains('u'),
    );
  } on FormatException catch (e) {
    throw ArgumentError('Invalid regular expression: ${e.message}');
  }
  final global = flags.contains('g');
  final matches = <RegExpMatch>[];
  for (final m in re.allMatches(text)) {
    matches.add(m);
    if (!global || matches.length >= 1000) break;
  }
  final sb = StringBuffer();
  sb.writeln('Pattern: /$pattern/${flags.replaceAll('g', '')}');
  sb.writeln('Matches: ${matches.length}${matches.length >= 1000 ? '+' : ''}');
  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    sb.writeln('[${i + 1}] ${m.start}..${m.end}  "${_tptVisible(m[0] ?? '')}"');
    for (var g = 1; g <= m.groupCount; g++) {
      final val = m.group(g);
      sb.writeln('    \$$g = ${val == null ? '(unmatched)' : '"${_tptVisible(val)}"'}');
    }
    final names = m.groupNames;
    for (final n in names) {
      final val = m.namedGroup(n);
      sb.writeln('    \$$n = ${val == null ? '(unmatched)' : '"${_tptVisible(val)}"'}');
    }
  }
  if (replacement.isNotEmpty) {
    String replacer(Match m) => replacement.replaceAllMapped(
          RegExp(r'\$(\d+|\{(\w+)\})'),
          (g) {
            if (g[2] != null) return (m as RegExpMatch).namedGroup(g[2]!) ?? '';
            final idx = int.tryParse(g[1] ?? '') ?? 0;
            return m.group(idx) ?? '';
          },
        );
    final replaced = global
        ? text.replaceAllMapped(re, replacer)
        : text.replaceFirstMapped(re, replacer);
    sb.writeln('');
    sb.writeln('Replaced (${global ? 'all' : 'first'}):');
    sb.writeln(replaced);
  }
  if (matches.isEmpty) {
    sb.writeln('');
    sb.writeln('No matches found.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: matches.isEmpty
        ? 'No matches.'
        : '${matches.length} match${matches.length == 1 ? '' : 'es'} found.',
    meta: {'matches': matches.length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsRegexPlayground() => [
        _txt('pattern', 'Regular expression', def: r'\b\w+@\w+\.\w+\b'),
        _txt('flags', 'Flags', def: 'g', hint: 'g, i, m, s, u'),
        _mult('text', 'Test text',
            def: 'Contact hello@example.com or sales@example.org for info.'),
        _txt('replacement', 'Replacement', def: r'[$0]'),
      ];
