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
          height: 290,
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
                bottom: 8,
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
                    const SizedBox(height: 2),
                    Text(
                      'Human Score $human%  ·  $verdict',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.hintColor,
                      ),
                    ),
                    if (confidence > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Confidence $confidence%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: theme.hintColor.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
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

  static const double startAngle = 3 * math.pi / 4; // 135° (Bottom Left - 0% AI / 100% Human)
  static const double sweepAngle = 3 * math.pi / 2; // 270° (Sweeps clockwise to Bottom Right - 100% AI / 0% Human)

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.54);
    final radius = math.min(size.width / 2, size.height * 0.60) - 34;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Outer background track.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, startAngle, sweepAngle, false, track);

    // Rainbow colorful speedometer arc segments:
    // Green (0% AI / 100% Human) → Lime → Yellow → Orange → Red (100% AI / 0% Human).
    const segments = 100;
    final segPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < segments; i++) {
      final t = i / (segments - 1);
      final hue = 140.0 * (1.0 - t); // 140° (vibrant green) → 60° (yellow) → 30° (orange) → 0° (red)
      segPaint.color = HSVColor.fromAHSV(1, hue, 0.86, 0.95).toColor();
      canvas.drawArc(
        rect,
        startAngle + sweepAngle * (i / segments),
        sweepAngle / segments + 0.004,
        false,
        segPaint,
      );
    }

    // Ticks + Labels (0, 20, 40, 60, 80, 100).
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

    // Arc End Labels: "HUMAN" at 0% (Left) and "AI" at 100% (Right).
    final humanLabelPainter = TextPainter(
      text: const TextSpan(
        text: 'HUMAN',
        style: TextStyle(
          color: Color(0xFF34D399),
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final humanPos = Offset(
      center.dx + math.cos(startAngle) * (radius - 22) - humanLabelPainter.width / 2,
      center.dy + math.sin(startAngle) * (radius - 22) - humanLabelPainter.height / 2,
    );
    humanLabelPainter.paint(canvas, humanPos);

    final aiLabelPainter = TextPainter(
      text: const TextSpan(
        text: 'AI',
        style: TextStyle(
          color: Color(0xFFFF5A5F),
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final aiPos = Offset(
      center.dx + math.cos(startAngle + sweepAngle) * (radius - 22) - aiLabelPainter.width / 2,
      center.dy + math.sin(startAngle + sweepAngle) * (radius - 22) - aiLabelPainter.height / 2,
    );
    aiLabelPainter.paint(canvas, aiPos);

    // Inner glow arc up to the current needle value.
    final valueAngle = startAngle + sweepAngle * value.clamp(0.0, 1.0);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = needleColor.withValues(alpha: 0.40)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawArc(rect, startAngle, sweepAngle * value.clamp(0.0, 1.0),
        false, glowPaint);

    // Speedometer Needle / Clock Hand.
    final needleLength = radius * 0.80;
    final tip = Offset(
      center.dx + math.cos(valueAngle) * needleLength,
      center.dy + math.sin(valueAngle) * needleLength,
    );
    final tail = Offset(
      center.dx - math.cos(valueAngle) * (radius * 0.18),
      center.dy - math.sin(valueAngle) * (radius * 0.18),
    );

    // Needle drop shadow.
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.60 : 0.25)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawLine(tail, tip, shadow);

    // Metallic Gradient Needle Body.
    final needle = Paint()
      ..shader = LinearGradient(
        colors: [needleColor.withValues(alpha: 0.35), needleColor],
      ).createShader(Rect.fromPoints(tail, tip))
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tail, tip, needle);
    canvas.drawCircle(
        tip, 4.2, Paint()..color = needleColor.withValues(alpha: 0.95));

    // Center Hub (Car gauge style).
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
      old.trackColor != trackColor ||
      old.isDark != isDark ||
      old.labelColor != labelColor;
}

