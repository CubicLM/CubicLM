part of '../../text_processing_toolkit_service.dart';

/// Text Tracker & Remover — tool implementation (text-tracker-remover).

TptResult _tptTextTrackerRemover(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final pattern = _s(v, 'pattern');
  if (pattern.isEmpty) return const TptResult(output: '', detail: 'Enter a word or pattern to remove.');
  final useRegex = _b(v, 'regex');
  final ignoreCase = _b(v, 'ignoreCase', true);
  final whole = _b(v, 'whole');
  final preserve = _b(v, 'preserveSpacing');
  final cleanup = _b(v, 'smartCleanup');

  late RegExp re;
  if (useRegex) {
    re = RegExp(pattern, caseSensitive: !ignoreCase);
  } else {
    var p = _escapeRegExp(pattern);
    if (whole) p = r'\b' + p + r'\b';
    re = RegExp(p, caseSensitive: !ignoreCase);
  }
  var count = 0;
  var out = input.replaceAllMapped(re, (m) {
    count++;
    if (preserve) {
      // Keep the removed region's layout (spaces for horizontal characters).
      return m[0]!.replaceAll(RegExp(r'[^\n]'), ' ');
    }
    return '';
  });
  if (cleanup) {
    if (!preserve) {
      out = out.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
      out = out.replaceAll(RegExp(r' +([,.;:!?])'), r'$1');
    }
    out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }
  return TptResult(
    output: out,
    detail: count == 0
        ? 'No matches found for "$pattern".'
        : 'Removed $count occurrence${count == 1 ? '' : 's'} of "$pattern".',
    meta: {'removed': count},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextTrackerRemover() => [
        _mult('input', 'Input', def: 'The quick brown fox jumps over the lazy dog.'),
        _txt('pattern', 'Word / pattern', def: 'quick'),
        _bool('regex', 'Regular expression'),
        _bool('ignoreCase', 'Ignore case', def: true),
        _bool('whole', 'Whole words only'),
        _bool('preserveSpacing', 'Preserve spacing'),
        _bool('smartCleanup', 'Smart whitespace cleanup'),
      ];
