part of 'thinking_orb.dart';

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.simTime,
    required this.state,
    required this.isDark,
  });

  final double simTime;
  final OrbState state;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _renderState(state, simTime, size.width, isDark);

    for (final l in frame.lines) {
      final gray = isDark ? (1 - l.ink) * 255 : l.ink * 255;
      final paint = Paint()
        ..color = Color.fromRGBO(
            gray.round(), gray.round(), gray.round(), l.alpha.clamp(0.0, 1.0))
        ..strokeWidth = l.width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(l.x1, l.y1), Offset(l.x2, l.y2), paint);
    }

    // Back-to-front for correct translucent overlap.
    final sorted = [...frame.dots]..sort((a, b) => a.y.compareTo(b.y));
    for (final d in sorted) {
      final gray = isDark ? (1 - d.ink) * 255 : d.ink * 255;
      final paint = Paint()
        ..color = Color.fromRGBO(
            gray.round(), gray.round(), gray.round(), d.alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(d.x, d.y), math.max(0.3, d.r), paint);
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.simTime != simTime || old.state != state || old.isDark != isDark;
}

// ════════════════════════════════════════════════════════════════════════
// Shimmer label (CSS .t-shimmer port)
// ════════════════════════════════════════════════════════════════════════

