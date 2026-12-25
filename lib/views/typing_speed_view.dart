import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/typing_speed_service.dart';
import '../theme/design_tokens.dart';
import 'typing_speed/typing_speed_meter.dart';
import 'typing_speed/typing_speed_presets.dart';
import 'typing_speed/typing_speed_track.dart';

part 'typing_speed/typing_speed_info.dart';
part 'typing_speed/typing_speed_input.dart';
part 'typing_speed/typing_speed_stats.dart';

/// Sentinel returned by the passage sheet when the user picks "Custom".
const TypingPassage _customSentinel =
    TypingPassage(id: '__custom__', title: '', text: '');

/// CubicType Speed Checker — typing race with an engine-start warm-up,
/// live speed stats, wrong-keyword tracking and four record cars
/// (present / past / lowest / best).
class TypingSpeedView extends StatefulWidget {
  const TypingSpeedView({super.key});

  @override
  State<TypingSpeedView> createState() => _TypingSpeedViewState();
}

class _TypingSpeedViewState extends State<TypingSpeedView>
    with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final TypingSpeedStore _store = TypingSpeedStore();
  final EngineIgnition _engine = TypingSpeedService.newIgnition();
  final LiveSpeed _live = TypingSpeedService.newLiveSpeed();

  Timer? _timer;
  TypingPreset _preset = TypingPreset.car;
  TypingPassage _passage = TypingSpeedService.passages().first;
  TypingRecordBook _book = TypingRecordBook.empty;
  TypingAnalysis _analysis = TypingAnalysis.empty;
  TypingAnalysis? _result;
  DateTime? _runStart;
  Duration _elapsed = Duration.zero;
  bool _ignoreChanges = false;
  bool _loading = true;
  String _notice = '';
  String _lastText = '';

  /// Live speed of the present car (rolling window, penalty applied).
  double _liveWpm = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBook();
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Leaving the app mid-run must not gift free time or leave a stalled
  /// engine waiting forever.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    if (_engine.isWarming) {
      _engine.reset();
      _clearInput();
      if (mounted) {
        setState(() {
          _notice = 'Left the app during warm-up — engine reset.';
          _analysis = TypingAnalysis.empty;
          _elapsed = Duration.zero;
          _liveWpm = 0;
        });
      }
    } else if (_engine.isRunning) {
      _finish(reason: 'Run ended when you left the app.');
    }
  }

  Future<void> _loadBook() async {
    final book = await _store.load();
    if (!mounted) return;
    setState(() {
      _book = book;
      _loading = false;
    });
  }

  /// setState wrapper usable from the `part` extensions.
  void applyState(void Function() fn) => setState(fn);

  // ── Engine loop ─────────────────────────────────────────────────

  void _tick() {
    if (!mounted) return;
    final now = DateTime.now();
    final before = _engine.phase;
    final phase = _engine.tick(now);

    if (before != EnginePhase.idle &&
        phase == EnginePhase.idle &&
        _engine.stalled) {
      // Stopped typing during READY/1/2/3 — engine dies, no test.
      _clearInput();
      setState(() {
        _notice = 'Engine stalled — you stopped typing during the '
            'countdown. Type continuously to start it again.';
        _analysis = TypingAnalysis.empty;
        _elapsed = Duration.zero;
        _liveWpm = 0;
      });
      return;
    }

    if (phase == EnginePhase.running && before != EnginePhase.running) {
      _startRun(now);
      return;
    }

    if (_engine.isRunning) {
      final start = _runStart;
      if (start == null) return;
      final elapsed = now.difference(start);
      final analysis = TypingSpeedService.analyze(
        reference: _passage.text,
        typed: _input.text,
        elapsed: elapsed,
      );
      final live = _live.wpmAt(now) * analysis.speedFactor;
      setState(() {
        _elapsed = elapsed;
        _analysis = analysis;
        _liveWpm = live;
      });
      if (analysis.complete) _finish();
    } else if (_engine.isWarming) {
      setState(() {});
    }
  }

  void _startRun(DateTime now) {
    _clearInput();
    _live.reset();
    _live.sample(now, 0);
    HapticFeedback.mediumImpact();
    setState(() {
      _runStart = now;
      _elapsed = Duration.zero;
      _analysis = TypingAnalysis.empty;
      _result = null;
      _notice = '';
      _liveWpm = 0;
    });
  }

  void _clearInput() {
    _ignoreChanges = true;
    _input.clear();
    _ignoreChanges = false;
    _lastText = '';
    _live.reset();
  }

  void _onChanged(String value) {
    if (_ignoreChanges) return;
    if (_engine.isFinished) return;

    // A big one-shot insert is a paste, not typing. Reject it.
    if (TypingSpeedService.isBulkInsert(_lastText, value)) {
      _ignoreChanges = true;
      _input.value = TextEditingValue(
        text: _lastText,
        selection: TextSelection.collapsed(offset: _lastText.length),
      );
      _ignoreChanges = false;
      setState(() =>
          _notice = 'Paste is disabled — type the passage yourself.');
      return;
    }
    _lastText = value;

    final now = DateTime.now();
    final before = _engine.phase;
    _engine.onKeystroke(now);
    if (before != _engine.phase) HapticFeedback.lightImpact();

    if (_engine.isRunning) {
      final start = _runStart;
      if (start == null) return;
      _live.sample(now, value.length);
      final elapsed = now.difference(start);
      final analysis = TypingSpeedService.analyze(
        reference: _passage.text,
        typed: value,
        elapsed: elapsed,
      );
      setState(() {
        _elapsed = elapsed;
        _analysis = analysis;
        _liveWpm = _live.wpmAt(now) * analysis.speedFactor;
      });
      if (analysis.complete) _finish();
    } else {
      setState(() => _notice = '');
    }
  }

  Future<void> _finish({String? reason}) async {
    if (!_engine.isRunning) return;
    final start = _runStart;
    final elapsed =
        start == null ? _elapsed : DateTime.now().difference(start);
    final finalAnalysis = TypingSpeedService.analyze(
      reference: _passage.text,
      typed: _input.text,
      elapsed: elapsed,
      finished: true,
    );
    _engine.finish();
    _clearInput();

    final recordable = TypingSpeedService.isRecordable(finalAnalysis, elapsed);
    if (recordable) {
      final book = await _store.add(TypingRecord(
        wpm: finalAnalysis.effectiveWpm,
        accuracy: finalAnalysis.accuracy,
        score: finalAnalysis.score,
        words: finalAnalysis.typedWords,
        mistakes: finalAnalysis.wrongWords,
        preset: _preset.label,
        at: DateTime.now(),
      ));
      if (!mounted) return;
      _book = book;
    }

    final shortNotice = recordable
        ? ''
        : 'Run too short to record — type at least '
            '${TypingSpeedService.minRecordWords} words in '
            '${TypingSpeedService.minRecordDuration.inSeconds}s.';
    setState(() {
      _result = finalAnalysis;
      _analysis = finalAnalysis;
      _elapsed = elapsed;
      _liveWpm = finalAnalysis.effectiveWpm;
      _notice = [
        if (reason != null) reason,
        if (shortNotice.isNotEmpty) shortNotice,
      ].join(' ');
    });
  }

  void _restart({TypingPassage? passage}) {
    _engine.reset();
    _clearInput();
    setState(() {
      if (passage != null) _passage = passage;
      _runStart = null;
      _elapsed = Duration.zero;
      _analysis = TypingAnalysis.empty;
      _result = null;
      _notice = '';
      _liveWpm = 0;
    });
    _focus.requestFocus();
  }

  Future<void> _clearRecords() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all records?'),
        content: Text(
          'This deletes your best, lowest and past cars. It cannot be undone.',
          style: appFont(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.clear();
    if (!mounted) return;
    setState(() => _book = TypingRecordBook.empty);
  }

  // ── Derived state ───────────────────────────────────────────────

  List<TrackRacer> get _racers {
    final live = _engine.isRunning || _engine.isFinished ? _liveWpm : 0.0;
    final saved = _result != null;
    final past = saved ? _book.previous : _book.latest;
    return [
      TrackRacer(
        label: 'Present car — this run',
        shortLabel: 'NOW',
        wpm: live,
        color: Dt.accent,
        isPresent: true,
      ),
      TrackRacer(
        label: 'Past car — record before this one',
        shortLabel: 'PAST',
        wpm: past?.wpm ?? 0,
        color: const Color(0xFF60A5FA),
      ),
      TrackRacer(
        label: 'Lowest car — your slowest record',
        shortLabel: 'LOW',
        wpm: _book.lowest?.wpm ?? 0,
        color: const Color(0xFFFF5A5F),
      ),
      TrackRacer(
        label: 'Best car — your fastest record',
        shortLabel: 'BEST',
        wpm: _book.best?.wpm ?? 0,
        color: const Color(0xFF34D399),
      ),
    ];
  }

  String get _overlay {
    if (_engine.isRunning) {
      final since = _runStart == null
          ? 99
          : DateTime.now().difference(_runStart!).inMilliseconds;
      return since < 900 ? 'GO!' : '';
    }
    if (_engine.isFinished) return 'FINISH';
    if (_engine.isWarming) return _engine.label;
    if (_engine.stalled) return 'STALLED';
    return '';
  }

  String get _hint {
    if (_engine.isWarming) return 'Keep typing — do not stop!';
    if (_engine.isRunning) return 'Type the passage above';
    if (_engine.isFinished) return 'Tap New race to run again';
    if (_engine.stalled) return 'Keep typing to ignite again';
    return 'Start typing to ignite the engine';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'CubicType Speed Checker',
          overflow: TextOverflow.ellipsis,
          style: appFont(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: 'How this tool works',
            icon: const Icon(LucideIcons.info, size: 20),
            onPressed: _showInfo,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _presetSelector(),
          const SizedBox(height: 10),
          _previewCard(),
          const SizedBox(height: 10),
          _passageCard(),
          const SizedBox(height: 10),
          _typingBox(),
          if (_notice.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: Colors.orangeAccent.withValues(alpha: 0.4)),
              ),
              child: Text(
                _notice,
                style: appFont(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.orangeAccent,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _actionRow(),
          const SizedBox(height: 12),
          _statsCard(),
          const SizedBox(height: 12),
          _mistakesCard(),
          const SizedBox(height: 12),
          _recordsCard(),
          if (_loading) ...[
            const SizedBox(height: 12),
            Center(
              child: Text(
                'Loading records…',
                style: appFont(fontSize: 11, color: theme.hintColor),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
