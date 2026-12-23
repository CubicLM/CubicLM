import 'dart:convert';
import 'dart:math' as math;

import 'package:get/get.dart';

import '../controllers/settings_controller.dart';
import 'cloud_service.dart';
import 'inference_service.dart';


part 'text_detector/text_detector_detect.dart';
part 'text_detector/text_detector_humanize.dart';
part 'text_detector/text_detector_model_client.dart';
part 'text_detector/text_detector_models.dart';
part 'text_detector/text_detector_sentences.dart';
part 'text_detector/text_detector_stats.dart';
/// Ensemble AI-text detector + humanizing rewriter.
///
/// Detection combines local stylometric signals with the user's configured
/// model as a second judge. No detector is infallible; results are an
/// estimate, not proof of authorship.
class TextDetectorService {
  TextDetectorService._();

  static const _aiPhrases = <String>[
    "in today's fast-paced",
    "in the ever-evolving",
    "ever-evolving landscape",
    "it is important to note",
    "it is worth noting",
    "it should be noted",
    "delve into",
    "tapestry",
    "navigating the complexities",
    "navigate the complexities",
    "navigating the intricacies",
    "plays a crucial role",
    "plays a pivotal role",
    "serves as a testament",
    "a testament to",
    "beacon of",
    "fostering a",
    "game-changer",
    "paradigm shift",
    "seamless integration",
    "holistic approach",
    "meticulously crafted",
    "it is essential to highlight",
    "multifaceted",
    "unlocking potential",
    "dive into",
    "deep dive",
    "vital component",
    "transformative journey",
    "resonate with",
    "comprehensive",
    "leverage",
    "seamless",
    "robust",
    "underscore",
    "pivotal",
    "landscape",
    "realm",
    "foster",
    "intricate",
    "meticulous",
    "unlock the",
    "empower",
    "cutting-edge",
    "not only",
    "but also",
    "it is essential to",
    "can be defined as",
    "this highlights the importance",
    // Bangla AI phrases & n-grams
    "বর্তমানের দ্রুত পরিবর্তনশীল যুগে",
    "এটি উল্লেখ করা গুরুত্বপূর্ণ",
    "গুরুত্বপূর্ণ ভূমিকা পালন করে",
    "একটি গুরুত্বপূর্ণ মাইলফলক",
    "সারসংক্ষেপ হিসেবে",
    "পরিশেষে বলা যায়",
    "নতুন দিগন্ত উন্মোচন করে",
    "সুদূরপ্রসারী প্রভাব",
    "সামগ্রিক দৃষ্টিভঙ্গি",
    "এক অনন্য দৃষ্টান্ত",
    "গুরুত্বপূর্ণ অবদান রাখে",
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


  static TextStats statsOf(String input) => _statsOfImpl(input);

  static List<SentenceScore> analyzeSentences(String input) =>
      _analyzeSentencesImpl(input);

  static TextDetectionResult analyzeHeuristics(String input) =>
      _analyzeHeuristicsImpl(input);

  static Future<TextDetectionResult> detect(
    String input, {
    bool useModel = true,
    void Function(String stage)? onStage,
  }) =>
      _detectImpl(input, useModel: useModel, onStage: onStage);

  static Future<String> rewriteHuman(
    String input, {
    int pass = 0,
    HumanizeTone tone = HumanizeTone.natural,
    List<String> feedback = const [],
    List<String> flaggedSentences = const [],
    void Function(String stage)? onStage,
  }) =>
      _rewriteHumanImpl(
        input,
        pass: pass,
        tone: tone,
        feedback: feedback,
        flaggedSentences: flaggedSentences,
        onStage: onStage,
      );
}
