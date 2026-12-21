import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Analog rainbow meter: 0 = human, 100 = AI. Needle + tick labels + readout.
class AiMeterGauge extends StatelessWidget {
  final int aiPercent;
  final String verdict;
  final int confidence;

  const AiMeterGauge({
    super.key,
    required this.aiPercent,
    required this.verdict,
    this.confidence = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: aiPercent / 100.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final ai = (value * 100).round();
        final human = 100 - ai;
        final needleColor = ai >= 70
            ? const Color(0xFFFF5A5F)
            : ai >= 40
                ? const Color(0xFFFFB020)
                : const Color(0xFF34D399);
        return SizedBox(
          height: 286,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _MeterPainter(
                    value: value,
                    needleColor: needleColor,
                    trackColor: theme.dividerColor.withValues(alpha: 0.35),
                    labelColor: theme.hintColor,
                    isDark: theme.brightness == Brightness.dark,
                  ),
                ),
              ),
              Positioned(
                bottom: 6,
                left: 16,
                right: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'AI $ai%',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.0,
                        color: needleColor,
                      ),
                    ),
                    Text(
                      'Human $human%  ·  $verdict',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.hintColor,
                      ),
                    ),
                    if (confidence > 0)
                      Text(
                        'Confidence $confidence%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: theme.hintColor.withValues(alpha: 0.8),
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

class _MeterPainter extends CustomPainter {
  final double value; // 0..1
  final Color needleColor;
  final Color trackColor;
  final Color labelColor;
  final bool isDark;

  _MeterPainter({
    required this.value,
    required this.needleColor,
    required this.trackColor,
    required this.labelColor,
    required this.isDark,
  });

  static const double startAngle = 3 * math.pi / 4; // 135°
  static const double sweepAngle = 3 * math.pi / 2; // 270°

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = math.min(size.width / 2, size.height * 0.62) - 34;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, startAngle, sweepAngle, false, track);

    // Rainbow segments.
    const segments = 100;
    final segPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < segments; i++) {
      final t = i / (segments - 1);
      final hue = 0.0 + 285.0 * t; // red → yellow → green → cyan → blue → violet
      segPaint.color = HSVColor.fromAHSV(1, hue % 360, 0.82, 0.96).toColor();
      canvas.drawArc(
        rect,
        startAngle + sweepAngle * (i / segments),
        sweepAngle / segments + 0.004,
        false,
        segPaint,
      );
    }

    // Ticks + labels.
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
        final label = (i * 5).toString();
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
        final lp = Offset(
          center.dx + math.cos(angle) * (radius + 28) - tp.width / 2,
          center.dy + math.sin(angle) * (radius + 28) - tp.height / 2,
        );
        tp.paint(canvas, lp);
      }
    }

    // Inner glow arc up to the value.
    final valueAngle = startAngle + sweepAngle * value.clamp(0.0, 1.0);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = needleColor.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawArc(rect, startAngle, sweepAngle * value.clamp(0.0, 1.0),
        false, glowPaint);

    // Needle.
    final needleLength = radius * 0.78;
    final tip = Offset(
      center.dx + math.cos(valueAngle) * needleLength,
      center.dy + math.sin(valueAngle) * needleLength,
    );
    final tail = Offset(
      center.dx - math.cos(valueAngle) * (radius * 0.18),
      center.dy - math.sin(valueAngle) * (radius * 0.18),
    );
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.55 : 0.22)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawLine(tail, tip, shadow);
    final needle = Paint()
      ..shader = LinearGradient(
        colors: [needleColor.withValues(alpha: 0.35), needleColor],
      ).createShader(Rect.fromPoints(tail, tip))
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tail, tip, needle);
    canvas.drawCircle(
        tip, 4.2, Paint()..color = needleColor.withValues(alpha: 0.95));

    // Hub.
    canvas.drawCircle(center, 13, Paint()..color = needleColor.withValues(alpha: 0.22));
    canvas.drawCircle(center, 8, Paint()..color = isDark ? const Color(0xFF1C1B1A) : Colors.white);
    canvas.drawCircle(center, 8, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = needleColor);
    canvas.drawCircle(center, 3.2, Paint()..color = needleColor);
  }

  @override
  bool shouldRepaint(covariant _MeterPainter old) =>
      old.value != value ||
      old.needleColor != needleColor ||
      old.isDark != isDark ||
      old.labelColor != labelColor;
}
