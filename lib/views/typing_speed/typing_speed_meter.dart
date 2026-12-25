import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/design_tokens.dart';
import 'typing_speed_presets.dart';

/// Analog meter with a clock hand driven by live typing speed.
///
/// This is the basic preset: no vehicles, just the needle moving in real
/// time with the user's typing (0 → [TypingPreset.maxWpm]).
class TypingSpeedMeter extends StatelessWidget {
  final double wpm;
  final TypingPreset preset;
  final String caption;
  final bool live;

  const TypingSpeedMeter({
    super.key,
    required this.wpm,
    required this.preset,
    this.caption = '',
    this.live = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = preset.fraction(wpm);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final shown = value * preset.maxWpm;
        return SizedBox(
          height: 250,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _SpeedMeterPainter(
                    value: value,
                    maxValue: preset.maxWpm,
                    live: live,
                    trackColor: theme.dividerColor.withValues(alpha: 0.35),
                    labelColor: theme.hintColor,
                    isDark: theme.brightness == Brightness.dark,
                  ),
                ),
              ),
              Positioned(
                bottom: 6,
                left: 12,
                right: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${preset.displaySpeed(shown).toStringAsFixed(0)} ${preset.unit}',
                      style: appFont(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                        color: _needleColor(value),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      caption.isEmpty
                          ? '${shown.toStringAsFixed(0)} WPM · ${preset.label}'
                          : caption,
                      textAlign: TextAlign.center,
                      style: appFont(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Color _needleColor(double value) {
  if (value >= 0.66) return const Color(0xFF34D399);
  if (value >= 0.33) return const Color(0xFFFFB020);
  return const Color(0xFFFF5A5F);
}

class _SpeedMeterPainter extends CustomPainter {
  final double value; // 0..1
  final double maxValue;
  final bool live;
  final Color trackColor;
  final Color labelColor;
  final bool isDark;

  _SpeedMeterPainter({
    required this.value,
    required this.maxValue,
    required this.live,
    required this.trackColor,
    required this.labelColor,
    required this.isDark,
  });

  static const double startAngle = 3 * math.pi / 4;
  static const double sweepAngle = 3 * math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = math.min(size.width / 2, size.height * 0.62) - 36;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.round
        ..color = trackColor,
    );

    // Rainbow arc: red (slow) → amber → green (fast).
    const segments = 90;
    final segPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < segments; i++) {
      final t = i / (segments - 1);
      final hue = 140.0 * t; // 0° red → 140° green
      segPaint.color = HSVColor.fromAHSV(1, hue, 0.86, 0.95).toColor();
      canvas.drawArc(
        rect,
        startAngle + sweepAngle * (i / segments),
        sweepAngle / segments + 0.004,
        false,
        segPaint,
      );
    }

    final tickPaint = Paint()
      ..color = labelColor.withValues(alpha: 0.75)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 20; i++) {
      final t = i / 20;
      final angle = startAngle + sweepAngle * t;
      final outer = Offset(
        center.dx + math.cos(angle) * (radius + 13),
        center.dy + math.sin(angle) * (radius + 13),
      );
      final inner = Offset(
        center.dx + math.cos(angle) * (radius + (i % 2 == 0 ? 5 : 8)),
        center.dy + math.sin(angle) * (radius + (i % 2 == 0 ? 5 : 8)),
      );
      canvas.drawLine(inner, outer, tickPaint);
      if (i % 4 == 0) {
        final label = (maxValue * t).round().toString();
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: labelColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            center.dx + math.cos(angle) * (radius + 28) - tp.width / 2,
            center.dy + math.sin(angle) * (radius + 28) - tp.height / 2,
          ),
        );
      }
    }

    final valueAngle = startAngle + sweepAngle * value.clamp(0.0, 1.0);
    final needleColor = _needleColor(value);

    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = needleColor.withValues(alpha: 0.40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Clock hand.
    final tip = Offset(
      center.dx + math.cos(valueAngle) * radius * 0.80,
      center.dy + math.sin(valueAngle) * radius * 0.80,
    );
    final tail = Offset(
      center.dx - math.cos(valueAngle) * radius * 0.18,
      center.dy - math.sin(valueAngle) * radius * 0.18,
    );
    canvas.drawLine(
      tail,
      tip,
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.6 : 0.25)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawLine(
      tail,
      tip,
      Paint()
        ..shader = LinearGradient(
          colors: [needleColor.withValues(alpha: 0.35), needleColor],
        ).createShader(Rect.fromPoints(tail, tip))
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
        tip, 4.2, Paint()..color = needleColor.withValues(alpha: 0.95));

    canvas.drawCircle(center, 13,
        Paint()..color = needleColor.withValues(alpha: 0.22));
    canvas.drawCircle(center, 8,
        Paint()..color = isDark ? const Color(0xFF1C1B1A) : Colors.white);
    canvas.drawCircle(
      center,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = needleColor,
    );
    canvas.drawCircle(center, 3.2, Paint()..color = needleColor);

    if (live) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'LIVE',
          style: TextStyle(
            color: needleColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - radius * 0.42));
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedMeterPainter old) =>
      old.value != value ||
      old.maxValue != maxValue ||
      old.live != live ||
      old.trackColor != trackColor ||
      old.labelColor != labelColor ||
      old.isDark != isDark;
}
