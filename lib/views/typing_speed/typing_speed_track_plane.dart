part of 'typing_speed_track.dart';

/// Vector twin-engine business jet for the plane preset: swept wing with
/// winglet, slung engine pod with nozzle + intake, sleek gradient fuselage,
/// tail fin / stabilizer, radome, cabin windows, bubble canopy, nav lights
/// and contrails while racing. Local origin = lane centre, facing right.
extension _TrackPlane on _TrackPainter {
  void _paintPlaneVehicle(
    Canvas canvas,
    Offset p,
    Color color,
    double time,
    bool racing,
    double wpm,
  ) {
    canvas.save();
    canvas.translate(p.dx, p.dy);
    final light = Color.lerp(color, Colors.white, 0.42)!;
    final dark = Color.lerp(color, const Color(0xFF07101F), 0.42)!;
    final deep = Color.lerp(color, const Color(0xFF07101F), 0.62)!;

    // ── Contrails (behind everything) ───────────────────────────
    if (racing) {
      final len = 36.0 + math.min(48.0, wpm * 0.95);

      // Engine exhaust plume trailing from the pod nozzle.
      final engineTrail = Rect.fromLTWH(-4.8 - len, 8.8, len, 2.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(engineTrail, const Radius.circular(1.2)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              Colors.white.withValues(alpha: 0.62),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(engineTrail),
      );
      // Brighter core right behind the nozzle.
      final core = Rect.fromLTWH(-4.8 - len * 0.34, 9.35, len * 0.34, 1.3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(core, const Radius.circular(0.65)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(core),
      );
      // Thin wisp off the tail cone.
      final tailTrail =
          Rect.fromLTWH(-34.4 - len * 0.5, -0.45, len * 0.5, 2.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(tailTrail, const Radius.circular(1.0)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              Colors.white.withValues(alpha: 0.34),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(tailTrail),
      );
      // Faint wingtip vortex.
      final vortex =
          Rect.fromLTWH(-11.6 - len * 0.42, 14.1, len * 0.42, 1.6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(vortex, const Radius.circular(0.8)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              Colors.white.withValues(alpha: 0.26),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(vortex),
      );
    }

    // ── Tail stabilizer (behind the fuselage) ───────────────────
    canvas.drawPath(
      Path()
        ..moveTo(-33.2, 0.8)
        ..lineTo(-21.5, 1.6)
        ..lineTo(-28.5, 6.4)
        ..lineTo(-35.2, 4.6)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [dark, deep],
        ).createShader(const Rect.fromLTRB(-35.5, 0.5, -21.0, 6.6)),
    );

    // ── Swept main wing ─────────────────────────────────────────
    final wing = Path()
      ..moveTo(10.0, 4.4)
      ..quadraticBezierTo(3.2, 10.2, -4.2, 14.6)
      ..quadraticBezierTo(-7.5, 15.7, -10.8, 15.0)
      ..quadraticBezierTo(-3.8, 10.2, -4.5, 5.2)
      ..close();
    canvas.drawPath(
      wing,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(const Rect.fromLTRB(-11.0, 4.0, 10.5, 15.6)),
    );
    // Leading-edge highlight.
    canvas.drawPath(
      Path()
        ..moveTo(8.8, 5.6)
        ..quadraticBezierTo(2.8, 10.3, -4.8, 14.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.50),
    );
    // Winglet.
    canvas.drawPath(
      Path()
        ..moveTo(-10.8, 15.0)
        ..lineTo(-14.2, 10.6)
        ..quadraticBezierTo(-13.0, 10.0, -12.3, 10.7)
        ..lineTo(-8.7, 14.2)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, dark],
        ).createShader(const Rect.fromLTRB(-14.5, 10.0, -8.5, 15.2)),
    );
    // Wingtip navigation light.
    canvas.drawCircle(
      const Offset(-11.6, 13.8),
      2.6,
      Paint()
        ..color = const Color(0x55FF5A5F)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.drawCircle(
      const Offset(-11.6, 13.8),
      1.1,
      Paint()..color = const Color(0xFFFF6B6B),
    );

    // ── Engine pod slung under the wing ─────────────────────────
    // Pylon (fuselage overlaps its top edge later).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(0.6, 4.8, 3.4, 3.6), const Radius.circular(1.0)),
      Paint()..color = const Color(0xFF6E7B8E),
    );
    final pod = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-3.6, 7.4, 17.0, 5.2),
      const Radius.circular(2.6),
    );
    canvas.drawRRect(
      pod,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFEDF3FA),
            Color(0xFF9BA7B8),
            Color(0xFF4A5566),
          ],
          stops: [0.0, 0.48, 1.0],
        ).createShader(const Rect.fromLTWH(-4.0, 7.0, 18.0, 6.0)),
    );
    // Exhaust nozzle (rear / left).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4.9, 8.0, 2.6, 4.0), const Radius.circular(1.1)),
      Paint()..color = const Color(0xFF2B3342),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4.9, 8.6, 1.0, 2.8), const Radius.circular(0.5)),
      Paint()..color = const Color(0xFF5B6678),
    );
    // Intake cowl + fan face (front / right).
    canvas.drawOval(
      const Rect.fromLTWH(10.7, 7.8, 3.4, 4.4),
      Paint()..color = const Color(0xFF1A2230),
    );
    canvas.drawOval(
      const Rect.fromLTWH(11.25, 8.25, 2.1, 3.5),
      Paint()..color = const Color(0xFF9FB6D0),
    );
    canvas.drawCircle(
      const Offset(12.2, 10.0),
      0.85,
      Paint()..color = const Color(0xFFE8EEF6),
    );
    // Pod highlight.
    canvas.drawLine(
      const Offset(-1.8, 8.2),
      const Offset(8.6, 8.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round,
    );

    // ── Fuselage ────────────────────────────────────────────────
    final fuselage = Path()
      ..moveTo(-34.5, 0.4)
      ..quadraticBezierTo(-27.0, -4.6, -17.0, -6.2)
      ..quadraticBezierTo(-5.0, -7.4, 5.0, -7.0)
      ..quadraticBezierTo(20.0, -6.6, 30.5, -3.0)
      ..quadraticBezierTo(36.5, -1.2, 40.2, 1.2)
      ..quadraticBezierTo(35.5, 2.9, 27.0, 4.3)
      ..quadraticBezierTo(12.0, 5.5, -2.0, 5.3)
      ..quadraticBezierTo(-19.0, 4.9, -34.5, 0.4)
      ..close();
    canvas.drawPath(
      fuselage,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(const Rect.fromLTRB(-35.0, -8.0, 41.0, 6.0)),
    );

    // ── Vertical stabilizer (tail fin) ──────────────────────────
    final fin = Path()
      ..moveTo(-19.5, -5.8)
      ..quadraticBezierTo(-22.6, -10.6, -26.6, -15.4)
      ..lineTo(-31.2, -14.9)
      ..quadraticBezierTo(-32.4, -7.6, -33.4, 0.2)
      ..close();
    canvas.drawPath(
      fin,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(const Rect.fromLTRB(-33.5, -15.6, -19.0, 0.5)),
    );
    // White fin tip accent.
    canvas.drawPath(
      Path()
        ..moveTo(-26.6, -15.4)
        ..lineTo(-31.2, -14.9)
        ..lineTo(-31.6, -11.6)
        ..lineTo(-25.1, -12.2)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.88),
    );

    // ── Radome (dark nose cap) ──────────────────────────────────
    canvas.drawPath(
      Path()
        ..moveTo(36.8, -0.7)
        ..quadraticBezierTo(38.5, 0.0, 40.2, 1.2)
        ..quadraticBezierTo(38.4, 2.0, 36.2, 2.45)
        ..quadraticBezierTo(35.8, 0.8, 36.8, -0.7)
        ..close(),
      Paint()..color = deep.withValues(alpha: 0.80),
    );

    // Belly shading + top highlight.
    canvas.drawPath(
      Path()
        ..moveTo(-25.0, 3.4)
        ..quadraticBezierTo(-6.0, 5.4, 16.0, 4.8)
        ..quadraticBezierTo(24.0, 4.4, 31.0, 3.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = deep.withValues(alpha: 0.40),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-17.0, -6.0)
        ..quadraticBezierTo(-5.0, -7.2, 5.0, -6.8)
        ..quadraticBezierTo(13.0, -6.4, 19.0, -5.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.48),
    );

    // Twin cheatlines sweeping from the tail up to the nose.
    canvas.drawPath(
      Path()
        ..moveTo(-33.4, 0.55)
        ..quadraticBezierTo(-14.0, -1.15, 8.0, -0.9)
        ..quadraticBezierTo(23.0, -0.7, 35.8, 1.0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.90),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-29.5, 2.1)
        ..quadraticBezierTo(-9.0, 1.1, 9.0, 1.35)
        ..quadraticBezierTo(21.0, 1.5, 31.8, 2.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.36),
    );

    // Cabin windows.
    final window = Paint()
      ..color = const Color(0xFFE6F3FF).withValues(alpha: 0.94);
    for (var i = 0; i < 10; i++) {
      final x = -12.5 + i * 3.05;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, -5.4, 1.8, 2.3), const Radius.circular(0.9)),
        window,
      );
    }

    // Bubble canopy near the nose.
    final canopy = Path()
      ..moveTo(19.8, -5.7)
      ..quadraticBezierTo(22.0, -8.2, 25.0, -7.8)
      ..quadraticBezierTo(28.6, -7.0, 31.0, -2.8)
      ..quadraticBezierTo(27.0, -3.8, 23.2, -4.4)
      ..quadraticBezierTo(21.2, -4.8, 19.8, -5.7)
      ..close();
    canvas.drawPath(
      canopy,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFD6ECFF),
            Color(0xFF4C82BD),
            Color(0xFF19355B),
          ],
        ).createShader(const Rect.fromLTRB(19.0, -9.0, 32.0, -2.0)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(21.4, -6.3)
        ..quadraticBezierTo(23.4, -7.5, 26.0, -7.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.68),
    );
    canvas.drawLine(
      const Offset(23.6, -7.6),
      const Offset(24.2, -4.35),
      Paint()
        ..color = deep.withValues(alpha: 0.55)
        ..strokeWidth = 0.8,
    );

    // Tail navigation light (soft twinkle).
    final navTwinkle = 0.65 + 0.35 * math.sin(time * 3.4);
    canvas.drawCircle(
      const Offset(-34.3, 0.4),
      1.15,
      Paint()..color = Colors.white.withValues(alpha: navTwinkle),
    );

    canvas.restore();
  }
}
