part of 'storage_analyzer_view.dart';

// ─────────────────────────────────────────────────────────────────────
// Custom Donut Chart Painter
// ─────────────────────────────────────────────────────────────────────
class _DonutChartPainter extends CustomPainter {
  final List<MapEntry<String, int>> kinds;
  final int totalBytes;
  final int? selectedIndex;
  final Color Function(String key) kindColor;
  final bool isDark;

  _DonutChartPainter({
    required this.kinds,
    required this.totalBytes,
    required this.selectedIndex,
    required this.kindColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 14;

    if (kinds.isEmpty || totalBytes <= 0) {
      final basePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..color = isDark ? Colors.grey.shade800 : Colors.grey.shade300;
      canvas.drawCircle(center, radius, basePaint);
      return;
    }

    var startAngle = -math.pi / 2; // Start from top center

    for (var i = 0; i < kinds.length; i++) {
      final sweepAngle = (kinds[i].value / totalBytes) * 2 * math.pi;
      final isSelected = selectedIndex == i;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 28 : 22
        ..strokeCap = StrokeCap.butt
        ..color = kindColor(kinds[i].key);

      if (isSelected) {
        // Draw subtle glow shadow behind selected arc
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..color = kindColor(kinds[i].key).withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          sweepAngle,
          false,
          glowPaint,
        );
      }

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle -
            (kinds.length > 1 ? 0.03 : 0), // Small gap between segments
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.kinds != kinds ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.totalBytes != totalBytes;
  }
}
