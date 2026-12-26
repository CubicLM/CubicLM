part of '../../text_processing_toolkit_service.dart';

/// Text Statistics — tool implementation (text-statistics).

TptResult _tptTextStatistics(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final words = _wordTokens(text);
  final chars = text.runes.length;
  final charsNoSpaces = text.replaceAll(RegExp(r'\s'), '').runes.length;
  final lines = text.isEmpty ? 0 : text.split('\n').length;
  final nonEmptyLines = text.split('\n').where((l) => l.trim().isNotEmpty).length;
  final sentences = RegExp(r'[^.!?]+[.!?]+|[^.!?]+$')
      .allMatches(text)
      .where((m) => m[0]!.trim().isNotEmpty)
      .length;
  final paragraphs = text.trim().isEmpty
      ? 0
      : text.trim().split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).length;
  final lowerWords = words.map((w) => w.toLowerCase()).toList();
  final uniqueWords = lowerWords.toSet().length;
  final avgLen = words.isEmpty
      ? 0.0
      : words.map((w) => w.length).reduce((a, b) => a + b) / words.length;
  String longest = '';
  for (final w in words) {
    if (w.length > longest.length) longest = w;
  }
  final readMins = words.length / 200;
  final speakMins = words.length / 130;
  final linesOut = <String>[
    'Characters (with spaces): $chars',
    'Characters (no spaces):   $charsNoSpaces',
    'Words:                    ${words.length}',
    'Unique words:             $uniqueWords',
    'Sentences:                $sentences',
    'Paragraphs:               $paragraphs',
    'Lines:                    $lines ($nonEmptyLines non-empty)',
    'Average word length:      ${avgLen.toStringAsFixed(2)}',
    'Longest word:             ${longest.isEmpty ? '—' : '$longest (${longest.length})'}',
    'Reading time:             ${_tptDurationLabel(readMins)}',
    'Speaking time:            ${_tptDurationLabel(speakMins)}',
    'Whitespace characters:    ${text.replaceAll(RegExp(r'\S'), '').runes.length}',
  ];
  return TptResult(
    output: linesOut.join('\n'),
    detail: 'Text statistics calculated.',
    meta: {
      'characters': chars,
      'charactersNoSpaces': charsNoSpaces,
      'words': words.length,
      'uniqueWords': uniqueWords,
      'sentences': sentences,
      'paragraphs': paragraphs,
      'lines': lines,
    },
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextStatistics() => [
        _mult('text', 'Text',
            def:
                'The quick brown fox jumps over the lazy dog. This sentence has several words!\n\nDoes it count paragraphs? Yes, it does.'),
      ];
