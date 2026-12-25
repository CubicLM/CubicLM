part of '../typing_speed_service.dart';

/// Word token: letters/digits (Latin + Bangla), inner apostrophes/hyphens.
final RegExp _wordRe =
    RegExp(r"[A-Za-z0-9\u0980-\u09FF]+(?:['’\-][A-Za-z0-9\u0980-\u09FF]+)*");

const String _closers = '"\')}»”’]';

/// Splits [text] into sentences on `.` `!` `?` and the Bangla danda `।`.
List<String> _splitSentences(String text) {
  final out = <String>[];
  final buf = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    buf.write(ch);
    if (ch == '.' || ch == '!' || ch == '?' || ch == '।') {
      var j = i + 1;
      while (j < text.length && _closers.contains(text[j])) {
        buf.write(text[j]);
        j++;
      }
      i = j - 1;
      final rest = j < text.length ? text.substring(j) : '';
      if (rest.isEmpty || RegExp(r'^\s').hasMatch(rest)) {
        final s = buf.toString().trim();
        if (s.isNotEmpty) out.add(s);
        buf.clear();
      }
    }
  }
  final tail = buf.toString().trim();
  if (tail.isNotEmpty) out.add(tail);
  return out;
}

/// Case/punctuation-insensitive word comparison key.
String _normWord(String w) {
  var s = w.toLowerCase().trim();
  s = s.replaceAll(RegExp(r"^[^A-Za-z0-9\u0980-\u09FF]+"), '');
  s = s.replaceAll(RegExp(r"[^A-Za-z0-9\u0980-\u09FF]+$"), '');
  return s;
}

/// Half-open word range `[start, end)` of one reference sentence.
class _SentenceRange {
  final int start;
  final int end;
  const _SentenceRange(this.start, this.end);
}

List<_SentenceRange> _sentenceRanges(String reference, int totalWords) {
  final sentences = _splitSentences(reference);
  final ranges = <_SentenceRange>[];
  var cursor = 0;
  for (final s in sentences) {
    final n = _wordRe.allMatches(s).length;
    if (n == 0) continue;
    ranges.add(_SentenceRange(cursor, cursor + n));
    cursor += n;
  }
  // Drift guard: if per-sentence counting lost or gained a word (odd
  // punctuation), stretch the last range to the real word total.
  if (ranges.isNotEmpty && cursor != totalWords) {
    final last = ranges.removeLast();
    ranges.add(_SentenceRange(last.start, totalWords));
  }
  return ranges;
}

int _sentenceOf(List<_SentenceRange> ranges, int wordIndex) {
  for (var i = 0; i < ranges.length; i++) {
    if (wordIndex < ranges[i].end) return i;
  }
  return ranges.isEmpty ? 0 : ranges.length - 1;
}

/// Compares [typed] against [reference] after [elapsed] of typing.
///
/// Words are matched positionally. The word the user is still typing
/// (no trailing separator yet) is NOT judged — otherwise every keystroke
/// would flash a wrong keyword and the car would stutter mid-word.
TypingAnalysis analyzeTyping({
  required String reference,
  required String typed,
  required Duration elapsed,
  bool finished = false,
}) {
  final refWords = [for (final m in _wordRe.allMatches(reference)) m.group(0)!];
  final ranges = _sentenceRanges(reference, refWords.length);

  final tokens = typed
      .split(RegExp(r'\s+'))
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();
  final endsWithSeparator =
      typed.isNotEmpty && RegExp(r'\s$').hasMatch(typed);
  // The trailing word is only judged once it is finished: either a
  // separator was typed, the whole passage was typed, the run ended, or
  // every reference word has been typed.
  final fullyTyped = typed.length >= reference.length;
  final allWordsTyped =
      refWords.isNotEmpty && tokens.length >= refWords.length;
  final completed = (endsWithSeparator || fullyTyped || finished || allWordsTyped)
      ? tokens.length
      : (tokens.isEmpty ? 0 : tokens.length - 1);

  final mistakes = <TypingMistake>[];
  var correctWords = 0;
  for (var i = 0; i < completed; i++) {
    if (i < refWords.length) {
      if (_normWord(tokens[i]) == _normWord(refWords[i])) {
        correctWords++;
      } else {
        mistakes.add(TypingMistake(
          wordIndex: i,
          sentenceIndex: _sentenceOf(ranges, i),
          expected: refWords[i],
          typed: tokens[i],
        ));
      }
    } else {
      mistakes.add(TypingMistake(
        wordIndex: i,
        sentenceIndex: ranges.isEmpty ? 0 : ranges.length - 1,
        expected: '',
        typed: tokens[i],
      ));
    }
  }

  final wrongSentences = <int>{for (final m in mistakes) m.sentenceIndex};
  var sentencesTyped = 0;
  for (final r in ranges) {
    if (completed >= r.end) sentencesTyped++;
  }

  final typedChars = typed.length;
  final n = math.min(typedChars, reference.length);
  var correctChars = 0;
  for (var i = 0; i < n; i++) {
    if (typed.codeUnitAt(i) == reference.codeUnitAt(i)) correctChars++;
  }

  final ms = elapsed.inMilliseconds;
  final minutes = ms / 60000.0;
  final seconds = ms / 1000.0;
  final accuracy = typedChars == 0 ? 0.0 : correctChars / typedChars;
  final grossWpm = minutes <= 0 ? 0.0 : (typedChars / 5.0) / minutes;
  final netWpm = minutes <= 0 ? 0.0 : (correctChars / 5.0) / minutes;

  // Every wrong keyword costs a little, every wrong sentence costs a lot:
  // writing a wrong sentence must visibly drop the car and the score.
  final penalty = mistakes.length * 0.04 + wrongSentences.length * 0.10;
  final speedFactor = (1.0 - penalty).clamp(0.35, 1.0);
  final effectiveWpm = netWpm * speedFactor;

  final rawScore = effectiveWpm * accuracy * 10 +
      sentencesTyped * 5 -
      wrongSentences.length * 20;
  final score = rawScore.isFinite ? math.max(0, rawScore.round()) : 0;

  return TypingAnalysis(
    referenceWords: refWords.length,
    typedWords: tokens.length,
    judgedWords: completed,
    correctWords: correctWords,
    wrongWords: mistakes.length,
    typedChars: typedChars,
    correctChars: correctChars,
    sentencesTotal: ranges.length,
    sentencesTyped: sentencesTyped,
    wrongSentences: wrongSentences.length,
    mistakes: mistakes,
    grossWpm: grossWpm,
    netWpm: netWpm,
    accuracy: accuracy,
    wordsPerSecond: seconds <= 0 ? 0.0 : tokens.length / seconds,
    wordsPerMillisecond: ms <= 0 ? 0.0 : tokens.length / ms,
    wordsPerNanosecond: ms <= 0 ? 0.0 : tokens.length / (ms * 1000000.0),
    speedFactor: speedFactor,
    effectiveWpm: effectiveWpm,
    score: score,
    complete: refWords.isNotEmpty && completed >= refWords.length,
  );
}
