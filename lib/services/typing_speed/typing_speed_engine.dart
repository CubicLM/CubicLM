part of '../typing_speed_service.dart';

/// Engine phases. READY → 1 → 2 → 3 are the warm-up the user must type
/// through; only after 3 does the test actually run.
enum EnginePhase { idle, ready, one, two, three, running, finished }

/// Ignition state machine for the typing race.
///
/// Rules (all enforced here, not in the UI):
/// * Nothing happens until the user starts typing.
/// * Warm-up advances READY → 1 → 2 → 3 only while the user KEEPS typing:
///   each stage needs [stageDuration] of time AND [minKeysPerStage]
///   keystrokes, and no pause longer than [maxIdleGap].
/// * If the user stops typing during READY/1/2/3 the engine stalls, the
///   warm-up is thrown away and the test cannot start — they must ignite
///   again. This is the anti-gaming guard: nobody can sit idle (or type one
///   key and stop) and claim a "lowest speed" record.
class EngineIgnition {
  /// Time each warm-up stage must be held.
  static const Duration stageDuration = Duration(milliseconds: 700);

  /// Longest allowed pause between keystrokes during warm-up.
  static const Duration maxIdleGap = Duration(milliseconds: 900);

  /// Keystrokes needed inside a single stage (prevents one-key mashing).
  static const int minKeysPerStage = 3;

  EnginePhase phase = EnginePhase.idle;

  /// True when the previous warm-up attempt failed because typing stopped.
  bool stalled = false;

  /// Total keystrokes seen since the last reset.
  int keystrokes = 0;

  /// Keystrokes inside the current warm-up stage.
  int stageKeys = 0;

  /// When the current warm-up stage began.
  DateTime? stageStart;

  /// When the engine reached [EnginePhase.running].
  DateTime? runStart;

  DateTime? _lastKey;

  bool get isWarming =>
      phase == EnginePhase.ready ||
      phase == EnginePhase.one ||
      phase == EnginePhase.two ||
      phase == EnginePhase.three;

  bool get isRunning => phase == EnginePhase.running;

  bool get isFinished => phase == EnginePhase.finished;

  /// 0..1 progress inside the current warm-up stage.
  double stageProgress(DateTime now) {
    final start = stageStart;
    if (!isWarming || start == null) return 0;
    final total = stageDuration.inMilliseconds;
    if (total <= 0) return 1;
    return (now.difference(start).inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// Big text for the preview screen during warm-up / start.
  String get label {
    switch (phase) {
      case EnginePhase.idle:
        return stalled ? 'STALLED' : 'READY';
      case EnginePhase.ready:
        return 'READY';
      case EnginePhase.one:
        return '1';
      case EnginePhase.two:
        return '2';
      case EnginePhase.three:
        return '3';
      case EnginePhase.running:
        return 'GO!';
      case EnginePhase.finished:
        return 'FINISH';
    }
  }

  /// Register typing activity. Starts warm-up from idle.
  void onKeystroke(DateTime now) {
    if (phase == EnginePhase.finished) return;
    if (phase == EnginePhase.idle) {
      phase = EnginePhase.ready;
      stageStart = now;
      stageKeys = 0;
      stalled = false;
    }
    if (phase == EnginePhase.running) {
      keystrokes++;
      _lastKey = now;
      return;
    }
    if (!isWarming) return;
    keystrokes++;
    stageKeys++;
    _lastKey = now;
  }

  /// Advance the machine. Call on a timer while the screen is visible.
  ///
  /// Returns the phase after the tick. Warm-up stalls when typing stops.
  EnginePhase tick(DateTime now) {
    if (phase == EnginePhase.idle ||
        phase == EnginePhase.running ||
        phase == EnginePhase.finished) {
      return phase;
    }
    final last = _lastKey;
    if (last != null && now.difference(last) > maxIdleGap) {
      _stall();
      return phase;
    }
    final start = stageStart;
    if (start == null) return phase;
    if (now.difference(start) < stageDuration) return phase;
    if (stageKeys < minKeysPerStage) return phase;

    switch (phase) {
      case EnginePhase.ready:
        phase = EnginePhase.one;
        break;
      case EnginePhase.one:
        phase = EnginePhase.two;
        break;
      case EnginePhase.two:
        phase = EnginePhase.three;
        break;
      case EnginePhase.three:
        phase = EnginePhase.running;
        runStart = now;
        break;
      case EnginePhase.idle:
      case EnginePhase.running:
      case EnginePhase.finished:
        break;
    }
    stageStart = now;
    stageKeys = 0;
    return phase;
  }

  void _stall() {
    phase = EnginePhase.idle;
    stalled = true;
    stageStart = null;
    stageKeys = 0;
    keystrokes = 0;
    _lastKey = null;
  }

  /// End the run (user tapped Finish or the passage is complete).
  void finish() {
    if (phase == EnginePhase.running) phase = EnginePhase.finished;
  }

  /// Back to a clean idle engine (new passage / restart).
  void reset() {
    phase = EnginePhase.idle;
    stalled = false;
    stageStart = null;
    runStart = null;
    stageKeys = 0;
    keystrokes = 0;
    _lastKey = null;
  }
}
