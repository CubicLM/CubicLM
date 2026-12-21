import 'dart:convert';
import 'dart:math' as math;

import 'package:get/get.dart';

import '../controllers/settings_controller.dart';
import 'cloud_service.dart';
import 'inference_service.dart';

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

class TextDetectionResult {
  final int aiProbability;
  final int confidence;
  final String verdict;
  final List<DetectionSignal> signals;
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
    this.modelError,
  });
}

/// Ensemble AI-text detector + humanizing rewriter.
///
/// Detection combines local stylometric signals with the user's configured
/// model as a second judge. No detector is infallible; results are an
/// estimate, not proof of authorship.
class TextDetectorService {
  TextDetectorService._();

  static const _aiPhrases = <String>[
    "in today's fast-paced",
    'in the ever-evolving',
    'it is important to note',
    'it is worth noting',
    'delve into',
    'delve',
    'tapestry',
    'navigate the complexities',
    'navigating the complexities',
    'plays a crucial role',
    'serves as a testament',
    'a testament to',
    'furthermore',
    'moreover',
    'in conclusion',
    'in summary',
    'overall,',
    'ultimately,',
    'comprehensive',
    'leverage',
    'seamless',
    'robust',
    'underscore',
    'pivotal',
    'landscape',
    'realm',
    'foster',
    'intricate',
    'meticulous',
    'unlock the',
    'empower',
    'cutting-edge',
    'game-changer',
    'paradigm shift',
    'not only',
    'but also',
    'it is essential to',
    'can be defined as',
    'this highlights the importance',
  ];

  static const _transitionWords = <String>[
    'furthermore',
    'moreover',
    'additionally',
    'consequently',
    'therefore',
    'however',
    'nevertheless',
    'nonetheless',
    'thus',
    'hence',
    'overall',
    'ultimately',
    'in conclusion',
    'in summary',
    'notably',
    'importantly',
    'significantly',
    'similarly',
    'likewise',
  ];

  static TextStats statsOf(String input) {
    final text = input.trim();
    final wordList =
        RegExp(r"[A-Za-z0-9]+(?:['’][A-Za-z]+)?").allMatches(text).map((m) => m.group(0)!.toLowerCase()).toList();
    final words = wordList.length;
    final sentences = text
        .split(RegExp(r'[.!?]+|\n+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final paragraphs = text
        .split(RegExp(r'\n\s*\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final lengths = sentences
        .map((s) => RegExp(r"[A-Za-z0-9]+(?:['’][A-Za-z]+)?").allMatches(s).length)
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
    var phraseHits = 0;
    for (final phrase in _aiPhrases) {
      phraseHits += RegExp(RegExp.escape(phrase)).allMatches(lower).length;
    }
    var transitionHits = 0;
    for (final word in _transitionWords) {
      transitionHits += RegExp('\\b${RegExp.escape(word)}\\b').allMatches(lower).length;
    }
    final contractions =
        RegExp(r"\b[a-z]+['’](?:t|s|re|ve|ll|d|m)\b").allMatches(lower).length;
    final firstPerson = RegExp(r'\b(?:i|me|my|mine|we|our|us)\b')
        .allMatches(lower)
        .length;
    final questions = '?'.allMatches(text).length;
    final exclamations = '!'.allMatches(text).length;
    final humanMarkers = contractions + firstPerson + questions * 2 + exclamations * 2;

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
    );
  }

  /// Pure local heuristic score, 0–100 AI probability.
  static TextDetectionResult analyzeHeuristics(String input) {
    final text = input.trim();
    final stats = statsOf(text);
    if (stats.words == 0) {
      return TextDetectionResult(
        aiProbability: 0,
        confidence: 0,
        verdict: 'No text',
        signals: const [],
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
      stats: stats,
      modelUsed: false,
    );
  }

  /// Ensemble detection: heuristics + configured AI model as a judge.
  static Future<TextDetectionResult> detect(
    String input, {
    bool useModel = true,
    void Function(String stage)? onStage,
  }) async {
    final text = input.trim();
    final base = analyzeHeuristics(text);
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
      var combined = judged.$1 * 0.6 + base.aiProbability * 0.4;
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
        stats: base.stats,
        modelUsed: true,
      );
    } catch (e) {
      return TextDetectionResult(
        aiProbability: base.aiProbability,
        confidence: base.confidence,
        verdict: base.verdict,
        signals: base.signals,
        stats: base.stats,
        modelUsed: false,
        modelError: e.toString(),
      );
    }
  }

  /// Rewrites text through the configured model. Facts, numbers, names and
  /// markdown structure are explicitly preserved.
  static Future<String> rewriteHuman(
    String input, {
    int pass = 0,
    List<String> feedback = const [],
    void Function(String stage)? onStage,
  }) async {
    final text = input.trim();
    if (text.isEmpty) throw Exception('Paste some text first.');
    onStage?.call(pass == 0 ? 'Rewriting like a human…' : 'Polishing pass ${pass + 1}…');
    final stats = statsOf(text);
    final maxTokens = (stats.words * 2 + 400).clamp(600, 4096);
    final raw = await _askModel(
      system:
          'You are a careful human editor. Rewrite text so it reads like a '
          'skilled human wrote it, without changing facts, numbers, names, '
          'citations, links, or meaning. Vary sentence length, remove formulaic '
          'AI phrasing and generic transitions, prefer concrete wording, use '
          'contractions only when natural, keep markdown structure, and do not '
          'add new claims. Never mention that you rewrote it. Output only the '
          'rewritten text.',
      prompt: [
        if (feedback.isNotEmpty)
          'Previous detector feedback to fix: ${feedback.join('; ')}',
        if (pass > 0)
          'This is polish pass ${pass + 1}. Make the rhythm less even and remove any remaining generic phrasing.',
        'TEXT:\n"""\n$text\n"""',
      ].join('\n\n'),
      temperature: 0.85,
      maxTokens: maxTokens,
    );
    if (raw == null) {
      throw Exception('No AI model is available. Load a local model or configure cloud mode.');
    }
    return _stripFences(raw);
  }

  static Future<String?> _askModel({
    required String system,
    required String prompt,
    required double temperature,
    required int maxTokens,
  }) async {
    final settings = Get.find<SettingsController>();
    final cloud = settings.inferenceMode.value == 'cloud';
    if (cloud) {
      final cs = Get.find<CloudService>();
      if (!cs.isConfigured) {
        throw Exception('Cloud mode is on but no provider is configured.');
      }
      return cs.sendMessage(
        messages: [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': prompt},
        ],
        maxTokens: maxTokens,
        temperature: temperature,
        includeTools: false,
      );
    }
    final inf = Get.find<InferenceService>();
    if (!inf.isModelLoaded.value) {
      throw Exception('No local model is loaded. Load one in Models or switch to cloud mode.');
    }
    final out = await inf.generate(
      prompt: prompt,
      systemPrompt: system,
      source: 'text_detector',
      temperatureOverride: temperature,
      maxTokensOverride: maxTokens,
    );
    if (out.trim().isEmpty || out.trim().startsWith('ERROR:')) {
      throw Exception(out.trim().isEmpty ? 'The model returned nothing.' : out.trim());
    }
    return out;
  }

  static (int, int, List<String>) _parseJudge(String raw) {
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

  static String _verdict(int ai) {
    if (ai >= 70) return 'Likely AI';
    if (ai >= 40) return 'Mixed signals';
    return 'Likely Human';
  }

  static double _paragraphCv(String text) {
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

  static String _stripFences(String s) {
    var out = s.trim();
    if (out.startsWith('```')) {
      out = out.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      if (out.endsWith('```')) out = out.substring(0, out.length - 3);
    }
    return out.trim();
  }
}
