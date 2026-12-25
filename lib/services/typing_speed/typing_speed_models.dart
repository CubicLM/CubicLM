part of '../typing_speed_service.dart';

/// A reference passage the user types against.
class TypingPassage {
  final String id;
  final String title;
  final String text;

  const TypingPassage({
    required this.id,
    required this.title,
    required this.text,
  });
}

/// One wrong keyword (or an extra word typed past the end of the passage).
class TypingMistake {
  /// Index in the reference word list (`typed` index for extra words).
  final int wordIndex;

  /// Reference sentence the mistake belongs to.
  final int sentenceIndex;

  /// Expected word — empty when the user typed an extra word.
  final String expected;

  /// What the user actually typed.
  final String typed;

  const TypingMistake({
    required this.wordIndex,
    required this.sentenceIndex,
    required this.expected,
    required this.typed,
  });

  bool get isExtra => expected.isEmpty;
}

/// Full analysis of a typing run (live or finished).
class TypingAnalysis {
  final int referenceWords;
  final int typedWords;

  /// Words already finished (a separator was typed after them) and
  /// therefore judged correct/wrong. The word still being typed is not.
  final int judgedWords;
  final int correctWords;
  final int wrongWords;
  final int typedChars;
  final int correctChars;
  final int sentencesTotal;
  final int sentencesTyped;
  final int wrongSentences;
  final List<TypingMistake> mistakes;

  /// Raw speed, ignoring mistakes.
  final double grossWpm;

  /// Speed counting only correctly typed characters.
  final double netWpm;

  /// 0..1 character accuracy.
  final double accuracy;

  final double wordsPerSecond;
  final double wordsPerMillisecond;
  final double wordsPerNanosecond;

  /// 1.0 when clean; every wrong keyword and wrong sentence cuts it.
  final double speedFactor;

  /// `netWpm * speedFactor` — what the present car actually drives at.
  final double effectiveWpm;

  final int score;

  /// True once the user has typed at least as many words as the passage has.
  final bool complete;

  const TypingAnalysis({
    required this.referenceWords,
    required this.typedWords,
    required this.judgedWords,
    required this.correctWords,
    required this.wrongWords,
    required this.typedChars,
    required this.correctChars,
    required this.sentencesTotal,
    required this.sentencesTyped,
    required this.wrongSentences,
    required this.mistakes,
    required this.grossWpm,
    required this.netWpm,
    required this.accuracy,
    required this.wordsPerSecond,
    required this.wordsPerMillisecond,
    required this.wordsPerNanosecond,
    required this.speedFactor,
    required this.effectiveWpm,
    required this.score,
    required this.complete,
  });

  static const TypingAnalysis empty = TypingAnalysis(
    referenceWords: 0,
    typedWords: 0,
    judgedWords: 0,
    correctWords: 0,
    wrongWords: 0,
    typedChars: 0,
    correctChars: 0,
    sentencesTotal: 0,
    sentencesTyped: 0,
    wrongSentences: 0,
    mistakes: <TypingMistake>[],
    grossWpm: 0,
    netWpm: 0,
    accuracy: 0,
    wordsPerSecond: 0,
    wordsPerMillisecond: 0,
    wordsPerNanosecond: 0,
    speedFactor: 1,
    effectiveWpm: 0,
    score: 0,
    complete: false,
  );
}

/// One saved run.
class TypingRecord {
  final double wpm;
  final double accuracy;
  final int score;
  final int words;
  final int mistakes;
  final String preset;
  final DateTime at;

  const TypingRecord({
    required this.wpm,
    required this.accuracy,
    required this.score,
    required this.words,
    required this.mistakes,
    required this.preset,
    required this.at,
  });

  Map<String, dynamic> toMap() => {
        'wpm': wpm,
        'accuracy': accuracy,
        'score': score,
        'words': words,
        'mistakes': mistakes,
        'preset': preset,
        'at': at.toIso8601String(),
      };

  static TypingRecord? fromMap(Map<String, dynamic> map) {
    final wpm = _asDouble(map['wpm']);
    if (wpm == null || !wpm.isFinite || wpm < 0) return null;
    return TypingRecord(
      wpm: wpm,
      accuracy: (_asDouble(map['accuracy']) ?? 0).clamp(0.0, 1.0),
      score: _asInt(map['score']),
      words: _asInt(map['words']),
      mistakes: _asInt(map['mistakes']),
      preset: (map['preset'] ?? '').toString(),
      at: DateTime.tryParse((map['at'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static double? _asDouble(Object? v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static int _asInt(Object? v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }
}

/// All saved runs, oldest → newest, plus the derived cars.
class TypingRecordBook {
  final List<TypingRecord> records;

  const TypingRecordBook(this.records);

  static const TypingRecordBook empty = TypingRecordBook(<TypingRecord>[]);

  bool get isEmpty => records.isEmpty;

  /// Most recent saved run.
  TypingRecord? get latest => records.isEmpty ? null : records.last;

  /// The run before [latest] — the "past" car once the current run is saved.
  TypingRecord? get previous =>
      records.length >= 2 ? records[records.length - 2] : null;

  /// Fastest saved run.
  TypingRecord? get best {
    TypingRecord? out;
    for (final r in records) {
      if (out == null || r.wpm > out.wpm) out = r;
    }
    return out;
  }

  /// Slowest saved run.
  TypingRecord? get lowest {
    TypingRecord? out;
    for (final r in records) {
      if (out == null || r.wpm < out.wpm) out = r;
    }
    return out;
  }
}
