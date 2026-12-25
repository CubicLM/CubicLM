part of '../typing_speed_service.dart';

/// Rolling speed over the last few seconds, so the present car reacts to
/// what the user is typing *right now* instead of the whole-run average.
///
/// Feed it on every text change ([sample]) and read [wpmAt] from the UI
/// tick. It returns 0 once the user has been idle for a moment, which makes
/// the car coast to a stop instead of pretending they are still fast.
class LiveSpeed {
  /// Window used to measure current speed.
  static const Duration window = Duration(seconds: 3);

  /// No keystroke for this long → speed reads 0.
  static const Duration idleCutoff = Duration(milliseconds: 2200);

  final List<({DateTime at, int chars})> _samples = [];

  bool get isEmpty => _samples.isEmpty;

  void reset() => _samples.clear();

  /// Records the current typed-character count at [now].
  void sample(DateTime now, int chars) {
    if (_samples.isNotEmpty &&
        _samples.last.chars == chars &&
        now.difference(_samples.last.at) < const Duration(milliseconds: 400)) {
      return;
    }
    _samples.add((at: now, chars: chars));
    final cutoff = now.subtract(window * 2);
    while (_samples.length > 2 && _samples.first.at.isBefore(cutoff)) {
      _samples.removeAt(0);
    }
  }

  /// Current words-per-minute over the rolling window, 0 when idle.
  double wpmAt(DateTime now) {
    if (_samples.length < 2) return 0;
    final last = _samples.last;
    if (now.difference(last.at) > idleCutoff) return 0;
    final windowStart = now.subtract(window);
    var baseChars = _samples.first.chars;
    var baseAt = _samples.first.at;
    for (final s in _samples) {
      if (s.at.isAfter(windowStart)) break;
      baseChars = s.chars;
      baseAt = s.at;
    }
    final chars = last.chars - baseChars;
    if (chars <= 0) return 0;
    final spanMs = last.at.difference(baseAt).inMilliseconds;
    if (spanMs <= 0) return 0;
    final wpm = (chars / 5.0) / (spanMs / 60000.0);
    return wpm.isFinite ? wpm : 0;
  }
}

/// True when [next] inserts a big chunk at once (paste / drag-drop /
/// keyboard suggestion), which is not typing and must not be scored.
bool _isBulkInsert(String prev, String next) =>
    next.length > prev.length && next.length - prev.length > 12;
