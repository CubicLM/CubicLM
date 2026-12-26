part of '../../text_processing_toolkit_service.dart';

/// Word Frequency — tool implementation (word-frequency).

TptResult _tptWordFrequency(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final words = _wordTokens(text).map((w) => w.toLowerCase()).toList();
  final counts = <String, int>{};
  for (final w in words) {
    counts[w] = (counts[w] ?? 0) + 1;
  }
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final maxC = entries.isEmpty ? 0 : entries.first.value;
  final sb = StringBuffer();
  sb.writeln('Total words: ${words.length}   Unique: ${entries.length}');
  sb.writeln('');
  for (final e in entries) {
    final barLen = maxC == 0 ? 0 : (e.value / maxC * 28).ceil();
    sb.writeln('${e.key.padRight(18)} ${e.value.toString().padLeft(4)}  ${'█' * barLen}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${entries.length} unique word${entries.length == 1 ? '' : 's'} counted.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsWordFrequency() => [
        _mult('text', 'Text',
            def:
                'the quick brown fox jumps over the lazy dog the fox runs fast and the dog sleeps'),
      ];
