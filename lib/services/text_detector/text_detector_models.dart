part of '../text_detector_service.dart';

/// Text statistics used by the heuristic detector and shown in the UI.
class TextStats {
  final int words;
  final int sentences;
  final int paragraphs;
  final double avgSentenceWords;
  final double sentenceBurstiness;
  final double lexicalDiversity;
  final int aiPhraseHits;
  final int transitionHits;
  final int humanMarkerHits;
  final double fleschScore;
  final String readabilityLabel;

  const TextStats({
    required this.words,
    required this.sentences,
    required this.paragraphs,
    required this.avgSentenceWords,
    required this.sentenceBurstiness,
    required this.lexicalDiversity,
    required this.aiPhraseHits,
    required this.transitionHits,
    required this.humanMarkerHits,
    this.fleschScore = 65.0,
    this.readabilityLabel = 'Standard',
  });
}

class DetectionSignal {
  final String label;
  final String detail;
  /// Positive = looks more AI, negative = looks more human.
  final double impact;

  const DetectionSignal({
    required this.label,
    required this.detail,
    required this.impact,
  });
}

class SentenceScore {
  final String text;
  /// 0–100 local AI likelihood estimate for this sentence.
  final int aiScore;
  final List<String> reasons;

  const SentenceScore({
    required this.text,
    required this.aiScore,
    required this.reasons,
  });
}

/// Rewrite tone for the AI Humanizer.
enum HumanizeTone {
  natural('Natural', 'Balanced everyday human voice with varied sentence rhythm.'),
  academic('Academic', 'Scholarly tone preserving technical terms and facts without stiff AI n-grams.'),
  professional('Professional', 'Direct, crisp workplace report writing.'),
  casual('Casual', 'Relaxed conversational phrasing with natural contractions.'),
  antiDetection('Deep Rewrite', 'Strongest transformation for stubborn robotic phrasing: high sentence burstiness, active voice, purged AI clichés. No rewrite can guarantee evasion across every detector.');

  final String label;
  final String instruction;
  const HumanizeTone(this.label, this.instruction);
}

class TextDetectionResult {
  final int aiProbability;
  final int confidence;
  final String verdict;
  final List<DetectionSignal> signals;
  final List<SentenceScore> sentences;
  final TextStats stats;
  final bool modelUsed;
  final String? modelError;

  const TextDetectionResult({
    required this.aiProbability,
    required this.confidence,
    required this.verdict,
    required this.signals,
    required this.stats,
    required this.modelUsed,
    this.sentences = const [],
    this.modelError,
  });
}

