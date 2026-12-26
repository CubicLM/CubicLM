part of '../../text_processing_toolkit_service.dart';

/// Keyword Density — tool implementation (keyword-density).

const Set<String> _tptStopWords = {
  'a', 'an', 'the', 'and', 'or', 'but', 'if', 'then', 'so', 'of', 'in', 'on',
  'at', 'to', 'from', 'for', 'by', 'with', 'as', 'is', 'are', 'was', 'were',
  'be', 'been', 'being', 'have', 'has', 'had', 'do', 'does', 'did', 'not',
  'no', 'this', 'that', 'these', 'those', 'it', 'its', 'i', 'you', 'he',
  'she', 'we', 'they', 'me', 'him', 'her', 'them', 'my', 'your', 'his',
  'their', 'our',
};

List<String> _tptDensityTokens(String text) {
  final out = <String>[];
  final sb = StringBuffer();
  void flush() {
    if (sb.isNotEmpty) {
      out.add(sb.toString().toLowerCase());
      sb.clear();
    }
  }

  for (final r in text.runes) {
    final ch = String.fromCharCode(r);
    final isWord = RegExp(r'[A-Za-z0-9\u00C0-\u02AF\u0370-\u1FFF\u2C00-\uD7FF]').hasMatch(ch) ||
        r == 0x2019 || r == 0x2018 || r == 0x27 || r == 0x2D;
    if (isWord) {
      sb.write(ch);
    } else {
      flush();
    }
  }
  flush();
  return out
      .map((t) => t.replaceAll(RegExp(r"^['\-]+|['\-]+$"), ''))
      .where((t) => t.isNotEmpty)
      .toList();
}

TptResult _tptKeywordDensity(Map<String, dynamic> v) {
  final text = _s(v, 'input');
  final n = _i(v, 'ngram', 1).clamp(1, 4);
  final stop = _b(v, 'stopwords', true);
  final minCount = _i(v, 'min', 2).clamp(1, 1000);
  final tokens = _tptDensityTokens(text);
  final grams = <String>[];
  for (var i = 0; i + n <= tokens.length; i++) {
    final slice = tokens.sublist(i, i + n);
    if (stop && n == 1 && _tptStopWords.contains(slice.first)) continue;
    grams.add(slice.join(' '));
  }
  final counts = <String, int>{};
  for (final g in grams) {
    counts[g] = (counts[g] ?? 0) + 1;
  }
  final total = grams.length;
  final rows = counts.entries.where((e) => e.value >= minCount).toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final sb = StringBuffer();
  sb.writeln('KEYWORD DENSITY ($n-gram${n == 1 ? '' : 's'})');
  sb.writeln('Total tokens: ${tokens.length}   Considered n-grams: $total   Unique: ${counts.length}');
  sb.writeln('');
  if (rows.isEmpty) {
    sb.writeln('No keywords meet the minimum count of $minCount.');
  } else {
    sb.writeln('${'Term'.padRight(28)} ${'Count'.padLeft(6)} ${'Density'.padLeft(9)}');
    sb.writeln('-' * 46);
    for (final e in rows) {
      final density = total == 0 ? 0.0 : e.value / total * 100;
      sb.writeln('${e.key.padRight(28)} ${e.value.toString().padLeft(6)} ${'${density.toStringAsFixed(2)}%'.padLeft(9)}');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} keyword${rows.length == 1 ? '' : 's'} at or above $minCount occurrence${minCount == 1 ? '' : 's'}.',
    meta: {'unique': counts.length, 'ngrams': total},
  );
}

// ── Base64 / hash / hex ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsKeywordDensity() => [
        _mult('input', 'Text',
            def:
                'The quick brown fox jumps over the lazy dog. The dog sleeps and the fox runs.'),
        _num('ngram', 'N-gram size', def: 1, min: 1, max: 4),
        _bool('stopwords', 'Exclude stopwords', def: true),
        _num('min', 'Minimum count', def: 2, min: 1, max: 100),
      ];
