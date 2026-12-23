part of '../text_detector_service.dart';

  /// Scores each sentence locally so the UI can highlight likely-AI lines.
  List<SentenceScore> _analyzeSentencesImpl(String input) {
    final text = input.trim();
    if (text.isEmpty) return const [];
    final rawSentences = RegExp(r'[^.!?\u0964\n]+[.!?\u0964]*')
        .allMatches(text)
        .map((m) => m.group(0)!.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (rawSentences.isEmpty) return const [];

    final lengths = rawSentences
        .map((s) =>
            RegExp(r"[A-Za-z0-9]+(?:['’][A-Za-z]+)?").allMatches(s).length)
        .toList();
    final meanLen = lengths.reduce((a, b) => a + b) / lengths.length;

    final out = <SentenceScore>[];
    for (var i = 0; i < rawSentences.length; i++) {
      final s = rawSentences[i];
      final lower = s.toLowerCase();
      final wordCount = lengths[i];
      if (wordCount < 4) {
        out.add(SentenceScore(text: s, aiScore: 15, reasons: const []));
        continue;
      }

      var score = 32.0;
      final reasons = <String>[];

      final phraseCount = _countAiPhrases(lower);
      if (phraseCount > 0) {
        score += (phraseCount * 22.0).clamp(0, 46);
        reasons.add('$phraseCount AI phrase${phraseCount == 1 ? '' : 's'}');
      }

      var transCount = 0;
      for (final word in TextDetectorService._transitionWords) {
        if (RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(lower)) {
          transCount++;
        }
      }
      if (transCount > 0) {
        score += (transCount * 14.0).clamp(0, 28);
        reasons.add('formal transition');
      }

      if (rawSentences.length >= 3 &&
          meanLen > 10 &&
          (wordCount - meanLen).abs() <= meanLen * 0.22) {
        score += 12;
        reasons.add('even length');
      }

      final hasContraction =
          RegExp(r"\b[a-z]+['’](?:t|s|re|ve|ll|d|m)\b").hasMatch(lower);
      final hasFirstPerson =
          RegExp(r'\b(?:i|me|my|mine|we|our|us)\b').hasMatch(lower) ||
              RegExp(r'(?:^|\s)(?:আমি|আমার|আমরা|আমাদের)(?:\s|[.,!?।])')
                  .hasMatch(lower);
      if (hasContraction) score -= 18;
      if (hasFirstPerson) score -= 10;
      if (s.endsWith('?') || s.endsWith('!')) score -= 12;

      out.add(SentenceScore(
        text: s,
        aiScore: score.round().clamp(0, 100),
        reasons: reasons,
      ));
    }
    return out;
  }

