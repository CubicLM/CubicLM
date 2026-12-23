part of '../text_detector_service.dart';

  /// Pure local heuristic score, 0–100 AI probability.
  TextDetectionResult _analyzeHeuristicsImpl(String input) {
    final text = input.trim();
    final stats = _statsOfImpl(text);
    if (stats.words == 0) {
      return TextDetectionResult(
        aiProbability: 0,
        confidence: 0,
        verdict: 'No text',
        signals: const [],
        sentences: const [],
        stats: stats,
        modelUsed: false,
      );
    }

    final burstAi =
        ((0.55 - stats.sentenceBurstiness) / 0.35 * 100).clamp(0.0, 100.0);
    final clicheAi =
        (stats.aiPhraseHits == 0 ? 0.0 : 10 + stats.aiPhraseHits * 22.0)
            .clamp(0.0, 100.0);
    final transitionRate =
        stats.words == 0 ? 0.0 : stats.transitionHits / stats.words * 100;
    final transitionAi = (transitionRate * 22).clamp(0.0, 100.0);
    final humanRate =
        stats.words == 0 ? 0.0 : stats.humanMarkerHits / stats.words * 100;
    final humanAi = (100 - humanRate * 12).clamp(0.0, 100.0);
    final paragraphCv = _paragraphCv(text);
    final uniformAi =
        ((0.5 - paragraphCv) / 0.35 * 100).clamp(0.0, 100.0);

    var score = burstAi * 0.34 +
        clicheAi * 0.24 +
        transitionAi * 0.16 +
        uniformAi * 0.12 +
        humanAi * 0.14;
    if (stats.words < 30) {
      score = 50 + (score - 50) * 0.5;
    }
    final ai = score.round().clamp(0, 100);
    final confidence =
        (30 + stats.words * 0.55).clamp(30, 72).round();

    final signals = <DetectionSignal>[];
    if (burstAi >= 58) {
      signals.add(DetectionSignal(
        label: 'Uniform sentence rhythm',
        detail:
            'Sentence lengths vary little (burstiness ${stats.sentenceBurstiness.toStringAsFixed(2)}).',
        impact: (burstAi - 50) / 100,
      ));
    } else if (burstAi <= 42) {
      signals.add(DetectionSignal(
        label: 'Varied sentence rhythm',
        detail:
            'Sentence lengths swing naturally (burstiness ${stats.sentenceBurstiness.toStringAsFixed(2)}).',
        impact: (burstAi - 50) / 100,
      ));
    }
    if (stats.aiPhraseHits > 0) {
      signals.add(DetectionSignal(
        label: 'Formulaic AI phrases',
        detail: '${stats.aiPhraseHits} common AI-style phrase(s) detected.',
        impact: (clicheAi - 50) / 100,
      ));
    }
    if (stats.transitionHits >= 2) {
      signals.add(DetectionSignal(
        label: 'Heavy transition words',
        detail: '${stats.transitionHits} formal transitions in ${stats.words} words.',
        impact: (transitionAi - 50) / 100,
      ));
    }
    if (humanAi <= 58) {
      signals.add(DetectionSignal(
        label: 'Conversational markers',
        detail:
            '${stats.humanMarkerHits} contractions / first-person / question markers.',
        impact: (humanAi - 50) / 100,
      ));
    }
    if (uniformAi >= 58) {
      signals.add(DetectionSignal(
        label: 'Uniform paragraph lengths',
        detail: 'Paragraphs are unusually even in length.',
        impact: (uniformAi - 50) / 100,
      ));
    }
    signals.sort((a, b) => b.impact.abs().compareTo(a.impact.abs()));

    return TextDetectionResult(
      aiProbability: ai,
      confidence: confidence,
      verdict: _verdict(ai),
      signals: signals.take(6).toList(),
      sentences: _analyzeSentencesImpl(text),
      stats: stats,
      modelUsed: false,
    );
  }

  /// Ensemble detection: heuristics + configured AI model as a judge.
  Future<TextDetectionResult> _detectImpl(
    String input, {
    bool useModel = true,
    void Function(String stage)? onStage,
  }) async {
    final text = input.trim();
    final base = _analyzeHeuristicsImpl(text);
    if (!useModel || base.stats.words < 25) return base;

    try {
      onStage?.call('Running model judge…');
      final raw = await _askModel(
        system:
            'You are an expert AI-text detector. Judge writing style, not topic. '
            'Look for uniform sentence rhythm, formulaic transitions, generic '
            'phrasing, low specificity, and lack of personal voice. Return ONLY JSON.',
        prompt:
            'Analyze this text and return JSON with keys: '
            'aiProbability (0-100 integer), confidence (0-100 integer), '
            'verdict ("likely_ai" | "mixed" | "likely_human"), '
            'signals (array of 2-4 short reasons).\n\n'
            'TEXT:\n"""\n${text.length > 6000 ? text.substring(0, 6000) : text}\n"""',
        temperature: 0.1,
        maxTokens: 500,
      );
      if (raw == null) return base;
      final judged = _parseJudge(raw);
      final disagreement = (judged.$1 - base.aiProbability).abs();
      // Equal weight: a small/local judge model is a second opinion,
      // not an authority — the deterministic heuristics anchor the score.
      var combined = judged.$1 * 0.5 + base.aiProbability * 0.5;
      if (disagreement > 35) {
        combined = 50 + (combined - 50) * (1 - (disagreement - 35) / 130);
      }
      final ai = combined.round().clamp(0, 100);
      final confidence =
          ((judged.$2 + base.confidence) / 2 - disagreement * 0.25)
              .clamp(35, 95)
              .round();
      final signals = <DetectionSignal>[
        for (final s in judged.$3)
          DetectionSignal(
            label: 'Model judge',
            detail: s,
            impact: (ai - 50) / 100 * 0.5,
          ),
        ...base.signals,
      ];
      signals.sort((a, b) => b.impact.abs().compareTo(a.impact.abs()));
      return TextDetectionResult(
        aiProbability: ai,
        confidence: confidence,
        verdict: _verdict(ai),
        signals: signals.take(7).toList(),
        sentences: base.sentences,
        stats: base.stats,
        modelUsed: true,
      );
    } catch (e) {
      return TextDetectionResult(
        aiProbability: base.aiProbability,
        confidence: base.confidence,
        verdict: base.verdict,
        signals: base.signals,
        sentences: base.sentences,
        stats: base.stats,
        modelUsed: false,
        modelError: e.toString(),
      );
    }
  }


  (int, int, List<String>) _parseJudge(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw const FormatException('Model judge did not return JSON.');
    }
    final map = jsonDecode(raw.substring(start, end + 1)) as Map<String, dynamic>;
    final ai = ((map['aiProbability'] as num?)?.round() ?? 50).clamp(0, 100);
    final conf = ((map['confidence'] as num?)?.round() ?? 55).clamp(0, 100);
    final signals = (map['signals'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(4)
            .toList() ??
        const <String>[];
    return (ai, conf, signals);
  }

  String _verdict(int ai) {
    if (ai >= 70) return 'Likely AI';
    if (ai >= 40) return 'Mixed signals';
    return 'Likely Human';
  }

