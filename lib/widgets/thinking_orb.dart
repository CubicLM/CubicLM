import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:google_fonts/google_fonts.dart';

part 'thinking_orb_band.dart';
part 'thinking_orb_models.dart';
part 'thinking_orb_painter.dart';
part 'thinking_orb_shimmer.dart';

/// Faithful Flutter port of the "Thinking orbs" particle engine
/// (orbs.jakubantalik.com). Each state is a 3D dot-cloud rendered on a
/// sphere with orthographic projection — pure grayscale ink that follows
/// the theme (white dots on dark, black dots on light), depth-modulated
/// alpha, and hard phase-continuous cuts between states.
///
/// States: Working, Searching, Solving, Listening, Connecting, Weaving,
/// Composing, Breathing, Shaping. With [autoCycle] the orb picks a random
/// state every few seconds; the label crossfades with a blur while the
/// text shimmers.
class ThinkingOrb extends StatefulWidget {
  const ThinkingOrb({
    super.key,
    this.size = 22,
    this.state,
    this.autoCycle = false,
    this.showLabel = false,
  });

  /// Rendered diameter in logical px. Presets are tuned for ~20 (inline)
  /// and ~64 (hero); other sizes interpolate the 20px preset.
  final double size;
  final OrbState? state;
  final bool autoCycle;
  final bool showLabel;

  @override
  State<ThinkingOrb> createState() => _ThinkingOrbState();
}

class _ThinkingOrbState extends State<ThinkingOrb>
    with SingleTickerProviderStateMixin {
  static const Duration _cyclePeriod = Duration(milliseconds: 2800);

  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _simTime = 0; // seconds, per-state speed applied
  Timer? _cycleTimer;
  late OrbState _state;

  @override
  void initState() {
    super.initState();
    _state = widget.state ?? OrbState.working;
    _ticker = createTicker(_onTick);
    if (!_reducedMotion) _ticker.start();
    if (widget.autoCycle && widget.state == null) {
      _cycleTimer = Timer.periodic(_cyclePeriod, (_) {
        if (!mounted || _reducedMotion) return;
        setState(() => _state = _randomNext(_state));
      });
    }
  }

  bool get _reducedMotion => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  // Sim time is never reset on state change — hard cut, continuous phase
  // (matches the reference engine's wall-clock behaviour).
  void _onTick(Duration elapsed) {
    if (!mounted) return;
    // Skip rebuild when the orb is offstage (TickerMode) or motion is reduced.
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (!tickerEnabled || _reducedMotion) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    _simTime += dt * _speedFor(_state, widget.size);
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant ThinkingOrb old) {
    super.didUpdateWidget(old);
    if (widget.state != null && widget.state != _state) {
      _state = widget.state!;
    }
  }

  static OrbState _randomNext(OrbState current) {
    final values = OrbState.values.where((s) => s != current).toList();
    return values[math.Random().nextInt(values.length)];
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // RepaintBoundary: the ticker repaints every frame — without it,
    // each tick also repaints the parent (chat list during streaming).
    final orb = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _OrbPainter(
          simTime: _simTime,
          state: _state,
          isDark: isDark,
        ),
      ),
    );

    if (!widget.showLabel) return orb;

    return Row(mainAxisSize: MainAxisSize.min, children: [
      orb,
      const SizedBox(width: 10),
      _ShimmerLabel(text: _state.label, isDark: isDark, key: ValueKey(_state)),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════════
// Engine
// ════════════════════════════════════════════════════════════════════════

double _hash(double a, double b) {
  final s = math.sin(a * 12.9898 + b * 78.233) * 43758.5453;
  return s - s.floorToDouble();
}

double _fract(double x) => x - x.floorToDouble();

double _angleDiff(double a, double b) =>
    math.atan2(math.sin(a - b), math.cos(a - b));

/// Fibonacci sphere point for index i of n → (x, y, z) unit vector.
(double, double, double) _fibPoint(int i, int n) {
  final golden = math.pi * (3 - math.sqrt(5));
  final y = 1 - 2 * (i + .5) / n;
  final r = math.sqrt(math.max(0, 1 - y * y));
  final o = i * golden;
  return (r * math.cos(o), y, r * math.sin(o));
}

