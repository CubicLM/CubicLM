import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'app_storage.dart';

part 'typing_speed/typing_speed_analyze.dart';
part 'typing_speed/typing_speed_engine.dart';
part 'typing_speed/typing_speed_live.dart';
part 'typing_speed/typing_speed_models.dart';
part 'typing_speed/typing_speed_passages.dart';
part 'typing_speed/typing_speed_store.dart';

/// CubicType Speed Checker — pure logic layer.
///
/// Everything here is deterministic and UI-free so it can be unit tested:
/// reference/typed text analysis (words, sentences, wrong keywords, rates),
/// the engine ignition state machine (READY → 1 → 2 → 3 → GO with a stall
/// rule) and the local record book (best / lowest / past runs).
///
/// The screen (`lib/views/typing_speed_view.dart`) only renders this state.
class TypingSpeedService {
  TypingSpeedService._();

  /// A run must reach this many typed words to become a record — stops
  /// "type one word and stop" from becoming the all-time lowest car.
  static const int minRecordWords = 10;

  /// …and must last at least this long.
  static const Duration minRecordDuration = Duration(seconds: 3);

  /// Built-in reference passages.
  static List<TypingPassage> passages() => kTypingPassages;

  /// Analyze [typed] against [reference] after [elapsed] of typing.
  /// Set [finished] when the run has ended, so the last word is judged
  /// even without a trailing space.
  static TypingAnalysis analyze({
    required String reference,
    required String typed,
    required Duration elapsed,
    bool finished = false,
  }) =>
      analyzeTyping(
        reference: reference,
        typed: typed,
        elapsed: elapsed,
        finished: finished,
      );

  /// Fresh ignition state machine (engine start / warm-up).
  static EngineIgnition newIgnition() => EngineIgnition();

  /// Fresh rolling-speed tracker for the present car.
  static LiveSpeed newLiveSpeed() => LiveSpeed();

  /// True when a text change inserted a large chunk at once (paste).
  static bool isBulkInsert(String prev, String next) => _isBulkInsert(prev, next);

  /// Validates a user-supplied custom passage. Returns null when usable,
  /// otherwise a short reason.
  static String? validatePassage(String text) {
    final words = referenceWords(text).length;
    if (words < 12) return 'Write at least 12 words so the run can be scored.';
    if (text.length > 1200) return 'Passage is too long — keep it under 1200 characters.';
    return null;
  }

  /// Whether a finished run is good enough to enter the record book.
  static bool isRecordable(TypingAnalysis analysis, Duration elapsed) =>
      analysis.typedWords >= minRecordWords &&
      elapsed >= minRecordDuration &&
      analysis.effectiveWpm.isFinite;

  /// Words of [text] in reading order (used for the live passage highlight).
  static List<String> referenceWords(String text) =>
      [for (final m in _wordRe.allMatches(text)) m.group(0)!];

  /// Start/end offsets of every word in [text], so the UI can colour words
  /// while still rendering the original punctuation and spacing.
  static List<({int start, int end})> wordSpans(String text) => [
        for (final m in _wordRe.allMatches(text)) (start: m.start, end: m.end),
      ];

  /// Sentence split on `.` `!` `?` and the Bangla danda `।`.
  static List<String> splitSentences(String text) => _splitSentences(text);
}
