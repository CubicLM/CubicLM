part of '../text_detector_service.dart';

  TextStats _statsOfImpl(String input) {
    final text = input.trim();
    final wordList =
        RegExp(r"[A-Za-z0-9\u0980-\u09FF]+(?:['’][A-Za-z]+)?")
            .allMatches(text)
            .map((m) => m.group(0)!.toLowerCase())
            .toList();
    final words = wordList.length;
    final sentences = text
        .split(RegExp(r'[.!?\u0964]+\n*|\n+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final paragraphs = text
        .split(RegExp(r'\n\s*\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final lengths = sentences
        .map((s) => RegExp(r"[A-Za-z0-9\u0980-\u09FF]+(?:['’][A-Za-z]+)?")
            .allMatches(s)
            .length)
        .where((n) => n > 0)
        .toList();
    final mean = lengths.isEmpty
        ? 0.0
        : lengths.reduce((a, b) => a + b) / lengths.length;
    final variance = lengths.isEmpty
        ? 0.0
        : lengths.map((n) => math.pow(n - mean, 2)).reduce((a, b) => a + b) /
            lengths.length;
    final cv = mean <= 0 ? 0.0 : math.sqrt(variance) / mean;

    final unique = wordList.toSet().length;
    final diversity = words == 0 ? 0.0 : unique / words;

    final lower = text.toLowerCase();
    final phraseHits = _countAiPhrases(lower);
    var transitionHits = 0;
    for (final word in TextDetectorService._transitionWords) {
      transitionHits +=
          RegExp('\\b${RegExp.escape(word)}\\b').allMatches(lower).length;
    }
    final contractions =
        RegExp(r"\b[a-z]+['’](?:t|s|re|ve|ll|d|m)\b").allMatches(lower).length;
    final firstPerson = RegExp(r'\b(?:i|me|my|mine|we|our|us|আমি|আমার|আমরা|আমাদের)\b')
        .allMatches(lower)
        .length;
    final questions = '?'.allMatches(text).length;
    final exclamations = '!'.allMatches(text).length;
    final humanMarkers = contractions + firstPerson + questions * 2 + exclamations * 2;

    var syllables = 0;
    for (final word in wordList) {
      syllables += _countSyllables(word);
    }
    final banglaWords = wordList
        .where((w) =>
            w.codeUnits.any((c) => c >= 0x0980 && c <= 0x09FF))
        .length;
    final mostlyBangla = words > 0 && banglaWords / words > 0.5;
    final flesch = mostlyBangla || words == 0 || sentences.isEmpty
        ? 65.0
        : (206.835 -
                (1.015 * (words / sentences.length)) -
                (84.6 * (syllables / words)))
            .clamp(0.0, 100.0);

    return TextStats(
      words: words,
      sentences: sentences.length,
      paragraphs: paragraphs.length,
      avgSentenceWords: mean,
      sentenceBurstiness: cv,
      lexicalDiversity: diversity,
      aiPhraseHits: phraseHits,
      transitionHits: transitionHits,
      humanMarkerHits: humanMarkers,
      fleschScore: flesch,
      readabilityLabel: mostlyBangla ? 'Bangla text' : _fleschLabel(flesch),
    );
  }

  int _countSyllables(String word) {
    var w = word.toLowerCase().trim();
    if (w.length <= 3) return 1;
    w = w.replaceAll(RegExp(r'(?:[^laeiouy]|ed|es|e)$'), '');
    w = w.replaceAll(RegExp(r'^y'), '');
    final matches = RegExp(r'[aeiouy]{1,2}').allMatches(w);
    return matches.isEmpty ? 1 : matches.length;
  }

  String _fleschLabel(double score) {
    if (score >= 80) return 'Easy Read';
    if (score >= 60) return 'Standard';
    if (score >= 45) return 'Fairly Hard';
    if (score >= 30) return 'Academic';
    return 'Technical';
  }


  double _paragraphCv(String text) {
    final paras = text
        .split(RegExp(r'\n\s*\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (paras.length < 2) return 0.5;
    final lens = paras
        .map((p) => RegExp(r"[A-Za-z0-9]+(?:['’][A-Za-z]+)?").allMatches(p).length)
        .toList();
    final mean = lens.reduce((a, b) => a + b) / lens.length;
    if (mean <= 0) return 0.5;
    final variance =
        lens.map((n) => math.pow(n - mean, 2)).reduce((a, b) => a + b) /
            lens.length;
    return math.sqrt(variance) / mean;
  }

/// Counts AI-phrase hits with word boundaries and without double-counting
/// overlapping phrases (e.g. "landscape" inside "landscapes" never counts,
/// and "ever-evolving landscape" counts once, not three times).
int _countAiPhrases(String lower) {
  final matches = <(int, int)>[];
  for (final phrase in TextDetectorService._aiPhrases) {
    final bangla = phrase.codeUnits.any((c) => c > 127);
    for (final m in RegExp(RegExp.escape(phrase)).allMatches(lower)) {
      if (_bounded(lower, m.start, m.end, bangla)) {
        matches.add((m.start, m.end));
      }
    }
  }
  matches.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : b.$2 - a.$2);
  var count = 0;
  var lastEnd = -1;
  for (final m in matches) {
    if (m.$1 >= lastEnd) {
      count++;
      lastEnd = m.$2;
    }
  }
  return count;
}

bool _bounded(String s, int start, int end, bool bangla) {
  bool isWord(int i) {
    if (i < 0 || i >= s.length) return false;
    final c = s.codeUnitAt(i);
    final asciiAlnum =
        (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
    if (!bangla) return asciiAlnum;
    return asciiAlnum || (c >= 0x0980 && c <= 0x09FF);
  }

  return !isWord(start - 1) && !isWord(end);
}


