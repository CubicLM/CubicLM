import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../theme/design_tokens.dart';
import 'typing_speed_presets.dart';

part 'typing_speed_track_bike.dart';
part 'typing_speed_track_car.dart';
part 'typing_speed_track_plane.dart';
part 'typing_speed_track_scenes.dart';

/// Fixed preview height (logical px). Four lanes live below the horizon.
const double kTrackPreviewHeight = 268;

/// Race preview: four lanes (present / past / lowest / best) with the
/// preset's own environment and vehicle, exhaust smoke while the engine
/// warms up, and the READY · 1 · 2 · 3 · GO overlay.
///
/// Everything is vector-drawn (no raster assets), so it stays crisp at any
/// density. Each preset has its own scene + vehicle:
/// * car   — neon night highway, sports coupe
/// * bike  — sunset mountain trail, sport motorcycle + rider
/// * plane — airfield runway under open sky, twin-engine jet
///
/// The preview only animates while warming up / racing / fading smoke, so
/// an idle screen costs no frames. The ticker stops itself when at rest.
class TypingTrackView extends StatefulWidget {
  final TypingPreset preset;
  final List<TrackRacer> racers;

  /// Engine is in warm-up (smoke from the silencer, countdown visible).
  final bool warming;

  /// Engine running — road scrolls, wheels spin, contrails appear.
  final bool running;

  /// Big overlay text (READY / 1 / 2 / 3 / GO! / STALLED / FINISH).
  final String overlay;

  /// 0..1 progress inside the current warm-up stage.
  final double stageProgress;

  /// Text under the overlay.
  final String hint;

  const TypingTrackView({
    super.key,
    required this.preset,
    required this.racers,
    this.warming = false,
    this.running = false,
    this.overlay = '',
    this.stageProgress = 0,
    this.hint = '',
  });

  @override
  State<TypingTrackView> createState() => _TypingTrackViewState();
}

class _TypingTrackViewState extends State<TypingTrackView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastElapsed;
  double _t = 0;
  double _scroll = 0;
  double _smoke = 0;

  bool get _shouldAnimate =>
      widget.warming || widget.running || _smoke > 0.02;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant TypingTrackView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preset != widget.preset) {
      _scroll = 0;
      _smoke = 0;
    }
    _syncTicker();
  }

  void _syncTicker() {
    if (_shouldAnimate) {
      if (!_ticker.isActive) {
        _lastElapsed = null;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  void _onTick(Duration elapsed) {
    final last = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = last == null
        ? 1 / 60.0
        : ((elapsed - last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _t += dt;
    if (widget.running) {
      final present = widget.racers.isEmpty ? 0.0 : widget.racers.first.wpm;
      _scroll += dt * (58 + present * 2.4);
    }
    if (widget.warming) {
      _smoke = math.min(1.0, _smoke + dt * 2.4);
    } else {
      _smoke = math.max(0.0, _smoke - dt * 1.6);
    }
    if (mounted) setState(() {});
    if (!_shouldAnimate) _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      height: kTrackPreviewHeight,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _TrackPainter(
                preset: widget.preset,
                racers: widget.racers,
                t: _t,
                scroll: _scroll,
                smoke: _smoke,
                running: widget.running,
                isDark: isDark,
              ),
            ),
            // Top HUD band: hint (left) + scene tag (right), and the race
            // overlay below them. Using a Column instead of fixed offsets
            // means a wrapped hint pushes the overlay down rather than
            // colliding with it, and neither ever covers a racer lane.
            // On very narrow previews the scene tag drops its text label so
            // the hint (and overlay) keep the full row width.
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: IgnorePointer(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactScene = constraints.maxWidth < 294;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: widget.hint.isEmpty
                                    ? const SizedBox.shrink()
                                    : _hintPill(),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _sceneTag(compact: compactScene),
                          ],
                        ),
                        if (widget.overlay.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Center(child: _overlayPill()),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overlayPill() {
    final tint = _overlayTint(widget.overlay);
    final textColor = _overlayText(widget.overlay);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('typing-track-overlay'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xE60A1020),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: Color.lerp(tint, Colors.white, 0.15)!
                  .withValues(alpha: 0.50),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: tint.withValues(alpha: 0.28),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Text(
            widget.overlay,
            style: appFont(
              fontSize: 34,
              height: 1.05,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.8,
              color: textColor,
            ),
          ),
        ),
        if (widget.warming) ...[
          const SizedBox(height: 5),
          SizedBox(
            key: const ValueKey('typing-track-progress'),
            width: 144,
            height: 5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: widget.stageProgress.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                builder: (context, value, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: Colors.white.withValues(alpha: 0.24)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: value.clamp(0.02, 1.0),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFFFB020),
                              Color.lerp(const Color(0xFFFFB020), Colors.white,
                                  0.35)!,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _hintPill() {
    return Container(
      key: const ValueKey('typing-track-hint'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Text(
        widget.hint,
        // When an overlay is showing the hint must stay one line so the
        // HUD band never pushes the overlay down into the racer lanes.
        maxLines: widget.overlay.isEmpty ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: appFont(
          fontSize: 11,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _sceneTag({required bool compact}) {
    final icon = Icon(
      widget.preset.sceneIcon,
      size: compact ? 13 : 11.5,
      color: Colors.white.withValues(alpha: 0.92),
    );
    return Container(
      key: const ValueKey('typing-track-scene-tag'),
      padding: compact
          ? const EdgeInsets.all(6)
          : const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: compact
          ? Semantics(
              label: widget.preset.sceneLabel,
              child: icon,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: 4),
                Text(
                  widget.preset.sceneLabel,
                  style: appFont(
                    fontSize: 8.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: Colors.white.withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
    );
  }

  static Color _overlayTint(String label) {
    switch (label) {
      case 'GO!':
        return const Color(0xFF34D399);
      case 'STALLED':
        return const Color(0xFFFF5A5F);
      case 'FINISH':
        return const Color(0xFFFBBF24);
      default:
        return const Color(0xFFFFB020);
    }
  }

  static Color _overlayText(String label) {
    switch (label) {
      case 'GO!':
        return const Color(0xFFB7F7D8);
      case 'STALLED':
        return const Color(0xFFFFC2C2);
      case 'FINISH':
        return const Color(0xFFFDE68A);
      default:
        return Colors.white;
    }
  }
}

/// Paints one frame of the race preview.
class _TrackPainter extends CustomPainter {
  final TypingPreset preset;
  final List<TrackRacer> racers;
  final double t;
  final double scroll;
  final double smoke;
  final bool running;
  final bool isDark;

  _TrackPainter({
    required this.preset,
    required this.racers,
    required this.t,
    required this.scroll,
    required this.smoke,
    required this.running,
    required this.isDark,
  });

  /// Shared vertical layout so scenes and lanes line up.
  double _horizon(Size s) => s.height * 0.34;
  double _laneTop(Size s) => s.height * 0.39 + 1;
  double _laneH(Size s) =>
      racers.isEmpty ? 1 : (s.height - _laneTop(s) - 8) / racers.length;

  double _wrap(double value, double span) =>
      ((value % span) + span) % span;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (preset) {
      case TypingPreset.car:
        _paintNightHighway(canvas, size);
        break;
      case TypingPreset.bike:
        _paintMountainTrail(canvas, size);
        break;
      case TypingPreset.plane:
        _paintAirfieldSky(canvas, size);
        break;
      case TypingPreset.meter:
        _paintPlainScene(canvas, size);
        break;
    }
    _paintLaneGuides(canvas, size);
    _paintFinishStrip(canvas, size);
    _paintRacers(canvas, size);
    _paintScrim(canvas, size);
    canvas.restore();
  }

  void _paintLaneGuides(Canvas canvas, Size size) {
    if (racers.isEmpty) return;
    final top = _laneTop(size);
    final laneH = _laneH(size);
    for (var i = 0; i < racers.length; i++) {
      final racer = racers[i];
      final y = top + laneH * i;
      if (racer.isPresent) {
        canvas.drawRect(
          Rect.fromLTWH(0, y + 1, size.width, laneH - 2),
          Paint()..color = racer.color.withValues(alpha: 0.10),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, y + 5, 3, laneH - 10),
            const Radius.circular(2),
          ),
          Paint()..color = racer.color.withValues(alpha: 0.95),
        );
      }
      if (i > 0) {
        final dash = Paint()
          ..color = Colors.white.withValues(alpha: 0.24)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        const period = 36.0;
        const len = 15.0;
        final off = scroll % period;
        for (var x = -period; x < size.width + period; x += period) {
          final x0 = x - off + 82;
          if (x0 > size.width) continue;
          canvas.drawLine(Offset(x0, y), Offset(x0 + len, y), dash);
        }
      }
    }
  }

  void _paintFinishStrip(Canvas canvas, Size size) {
    final x = size.width - 17;
    final top = _laneTop(size) - 2;
    final bottom = size.height - 8;
    const cell = 4.5;
    var row = 0;
    for (var y = top; y < bottom; y += cell, row++) {
      final h = math.min(cell, bottom - y);
      for (var c = 0; c < 2; c++) {
        final light = (row + c).isEven;
        canvas.drawRect(
          Rect.fromLTWH(x + c * cell, y, cell, h),
          Paint()
            ..color = light
                ? Colors.white.withValues(alpha: 0.80)
                : Colors.black.withValues(alpha: 0.46),
        );
      }
    }
  }

  void _paintRacers(Canvas canvas, Size size) {
    if (racers.isEmpty) return;
    final top = _laneTop(size);
    final laneH = _laneH(size);
    // Leave a gutter after the lane-label column so the present racer's
    // exhaust plume stays visible behind the vehicle instead of sliding
    // underneath the label pill. Scales with preview width so the race
    // track still has room on narrow phones.
    final xMin =
        math.min(148.0, math.max(120.0, size.width * 0.40));
    final xMax = math.max(xMin + 24.0, size.width - 62.0);
    for (var i = 0; i < racers.length; i++) {
      final racer = racers[i];
      final cy = top + laneH * (i + 0.5);
      final frac = preset.fraction(racer.wpm);
      final x = xMin + (xMax - xMin) * frac;
      final isPlane = preset == TypingPreset.plane;
      final bobAmp =
          isPlane ? (running ? 2.2 : 0.9) : (running ? 0.9 : 0.0);
      final bob = bobAmp == 0.0
          ? 0.0
          : math.sin(t * (isPlane ? 2.1 : 11.0) + i * 1.4) * bobAmp;
      final pos = Offset(x, cy + bob + (isPlane ? -1.5 : 0.0));

      if (racer.isPresent && smoke > 0.02) {
        _paintExhaust(canvas, pos, racer.color);
      }
      switch (preset) {
        case TypingPreset.car:
          _paintCarVehicle(canvas, pos, racer.color, scroll / 8.2);
          break;
        case TypingPreset.bike:
          _paintBikeVehicle(canvas, pos, racer.color, scroll / 7.4);
          break;
        case TypingPreset.plane:
          _paintPlaneVehicle(
              canvas, pos, racer.color, t, running, racer.wpm);
          break;
        case TypingPreset.meter:
          _paintCarVehicle(canvas, pos, racer.color, scroll / 8.2);
          break;
      }
      _paintRacerLabel(canvas, racer, cy);
    }
  }

  Offset _exhaustOffset() {
    switch (preset) {
      case TypingPreset.bike:
        return const Offset(-27.5, 7.5);
      case TypingPreset.plane:
        return const Offset(-6.8, 10.0);
      case TypingPreset.car:
      case TypingPreset.meter:
        return const Offset(-33.0, 7.5);
    }
  }

  /// Silencer smoke puffs during warm-up (present racer only).
  void _paintExhaust(Canvas canvas, Offset pos, Color color) {
    final amount = smoke.clamp(0.0, 1.0);
    if (amount <= 0.02) return;
    final origin = pos + _exhaustOffset();
    final isPlane = preset == TypingPreset.plane;
    final puff = isPlane ? const Color(0xFFEAF4FF) : const Color(0xFFE8ECF2);
    final spread = isPlane ? 1.1 : 1.0;
    for (var i = 0; i < 8; i++) {
      final phase = (t * 1.5 + i / 8) % 1.0;
      // Billow up and back from the silencer: a mostly vertical plume stays
      // readable even when the present racer sits right beside its label.
      final dx = -(2.0 + phase * 19.0 * spread) - (i.isEven ? 0 : 2.5);
      final dy = -phase * 22.0 -
          (i.isEven ? phase * 5.0 : 0) +
          math.sin(phase * 6 + i * 1.7) * 2.2;
      final r = 2.4 + phase * 7.0;
      final alpha = ((1 - phase) * 0.56 * amount *
              math.min(1.0, phase * 6 + 0.25))
          .clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(origin.dx + dx, origin.dy + dy),
        r,
        Paint()
          ..color = puff.withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
    }
    canvas.drawCircle(
      origin,
      4.2,
      Paint()
        ..color = color.withValues(alpha: 0.65 * amount)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      origin,
      1.6,
      Paint()..color = const Color(0xFFFFF1D6).withValues(alpha: 0.95 * amount),
    );
  }

  /// Compact lane label: colour dot + short name + display speed. The dot
  /// and name carry identity, so colour is never the only cue.
  void _paintRacerLabel(Canvas canvas, TrackRacer racer, double cy) {
    final speed = preset.displaySpeed(racer.wpm).toStringAsFixed(0);
    final tp = TextPainter(
      text: TextSpan(
        text: '${racer.shortLabel}  $speed',
        style: appFont(
          color: Colors.white,
          fontSize: 9.5,
          height: 1.0,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    const h = 20.0;
    const left = 8.0;
    final w = tp.width + 24;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, cy - h / 2, w, h),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      rect.shift(const Offset(0, 1.2)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color =
            Colors.black.withValues(alpha: racer.isPresent ? 0.68 : 0.46),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = racer.isPresent ? 1.4 : 1.0
        ..color = racer.color
            .withValues(alpha: racer.isPresent ? 0.95 : 0.55),
    );
    canvas.drawCircle(
      Offset(left + 8.5, cy),
      2.6,
      Paint()..color = racer.color,
    );
    tp.paint(canvas, Offset(left + 15, cy - tp.height / 2));
  }

  void _paintScrim(Canvas canvas, Size size) {
    final topRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.25);
    canvas.drawRect(
      topRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.40),
            Colors.transparent,
          ],
        ).createShader(topRect),
    );
    final bottomRect = Rect.fromLTWH(0, size.height - 34, size.width, 34);
    canvas.drawRect(
      bottomRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.30),
          ],
        ).createShader(bottomRect),
    );
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) =>
      old.preset != preset ||
      old.t != t ||
      old.scroll != scroll ||
      old.smoke != smoke ||
      old.running != running ||
      old.isDark != isDark ||
      !identical(old.racers, racers);
}
