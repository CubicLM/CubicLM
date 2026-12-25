part of 'typing_speed_track.dart';

/// Vector sports coupe for the car preset: ground shadow, headlight beam,
/// gradient body, canopy glass, livery stripe, spoiler, lights, silencer and
/// spinning five-spoke wheels. Local origin = lane centre, facing right.
extension _TrackCar on _TrackPainter {
  void _paintCarVehicle(Canvas canvas, Offset p, Color color, double spin) {
    canvas.save();
    canvas.translate(p.dx, p.dy);
    final light = Color.lerp(color, Colors.white, 0.34)!;
    final dark = Color.lerp(color, const Color(0xFF05070D), 0.42)!;
    final deep = Color.lerp(color, const Color(0xFF05070D), 0.62)!;

    // Ground contact shadow.
    canvas.drawOval(
      Rect.fromCenter(
          center: const Offset(0, 12.6), width: 62, height: 7.5),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
    );

    // Headlight beam cast forward onto the road.
    const beamRect = Rect.fromLTWH(28, -7, 44, 16);
    final beam = Path()
      ..moveTo(27.5, 0.2)
      ..lineTo(71, -6.5)
      ..lineTo(71, 8.5)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x66FFF1B8), Color(0x00FFF1B8)],
        ).createShader(beamRect),
    );

    // Body silhouette: long hood, fastback roof, short rear deck.
    final body = Path()
      ..moveTo(-28.0, 7.2)
      ..lineTo(-30.6, 3.6)
      ..quadraticBezierTo(-31.4, 0.4, -27.6, -1.8)
      ..lineTo(-23.8, -3.4)
      ..lineTo(-20.5, -4.4)
      ..quadraticBezierTo(-15.0, -8.6, -9.5, -11.6)
      ..quadraticBezierTo(-6.5, -13.2, -1.5, -13.2)
      ..lineTo(3.5, -13.0)
      ..quadraticBezierTo(7.6, -12.4, 11.2, -8.2)
      ..quadraticBezierTo(13.0, -6.4, 16.6, -5.6)
      ..lineTo(24.5, -4.2)
      ..quadraticBezierTo(30.2, -3.0, 31.6, 0.4)
      ..quadraticBezierTo(32.2, 3.4, 29.6, 6.6)
      ..lineTo(25.0, 7.8)
      ..lineTo(-24.0, 7.8)
      ..close();
    const bodyRect = Rect.fromLTRB(-32, -14, 33, 9);
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(bodyRect),
    );

    // Roof highlight.
    canvas.drawPath(
      Path()
        ..moveTo(-8.8, -11.4)
        ..quadraticBezierTo(-5.5, -12.6, -1.2, -12.6)
        ..lineTo(3.2, -12.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    // Canopy glass with B-pillar and glint.
    final glass = Path()
      ..moveTo(-15.2, -6.4)
      ..quadraticBezierTo(-11.5, -10.2, -6.4, -11.6)
      ..quadraticBezierTo(-3.4, -12.2, -0.3, -12.2)
      ..lineTo(2.4, -12.0)
      ..quadraticBezierTo(5.6, -11.2, 8.6, -7.6)
      ..lineTo(9.4, -6.2)
      ..close();
    canvas.drawPath(
      glass,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA6D8FF), Color(0xFF2C507F), Color(0xFF13233F)],
        ).createShader(const Rect.fromLTRB(-16, -13, 10, -5)),
    );
    canvas.drawLine(
      const Offset(-3.4, -12.1),
      const Offset(-4.6, -6.2),
      Paint()
        ..color = dark.withValues(alpha: 0.85)
        ..strokeWidth = 1.3,
    );
    canvas.drawLine(
      const Offset(-11.5, -9.6),
      const Offset(-7.4, -11.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round,
    );
    // Door mirror at the base of the A-pillar.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8.3, -7.6, 3.6, 2.1),
        const Radius.circular(0.9),
      ),
      Paint()..color = dark,
    );
    canvas.drawLine(
      const Offset(9.0, -7.1),
      const Offset(10.8, -7.1),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..strokeWidth = 0.6
        ..strokeCap = StrokeCap.round,
    );

    // Side reflection streak + lower skirt.
    canvas.drawLine(
      const Offset(-23.5, 2.5),
      const Offset(20.0, 2.1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.20),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-25, 6.0, 49, 1.8),
      Paint()..color = deep.withValues(alpha: 0.9),
    );

    // Racing livery stripe.
    canvas.drawRect(
      const Rect.fromLTWH(-27, 0.2, 50, 1.9),
      Paint()..color = Colors.white.withValues(alpha: 0.78),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-27, 2.7, 50, 0.9),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // Door seam + handle.
    canvas.drawPath(
      Path()
        ..moveTo(-1.2, -6.0)
        ..quadraticBezierTo(0.6, -1.0, -0.2, 5.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-7.4, -3.2, 5, 1.6), const Radius.circular(0.8)),
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );

    // Rear spoiler.
    canvas.drawPath(
      Path()
        ..moveTo(-27.2, -2.8)
        ..lineTo(-22.8, -2.8)
        ..lineTo(-22.4, -5.4)
        ..lineTo(-25.4, -5.4)
        ..close(),
      Paint()..color = dark,
    );
    canvas.drawLine(
      const Offset(-28.8, -5.6),
      const Offset(-20.6, -6.0),
      Paint()
        ..color = Color.lerp(color, Colors.white, 0.18)!
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Wheel arches cut into the body, then wheels sit inside them.
    final arch = Paint()..color = const Color(0xFF070A10);
    canvas.drawCircle(const Offset(-17, 8), 9.7, arch);
    canvas.drawCircle(const Offset(17, 8), 9.7, arch);

    // Tail light + glow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-31.4, -0.4, 4.4, 2.4), const Radius.circular(1.1)),
      Paint()..color = const Color(0xFFFF3B4E),
    );
    canvas.drawCircle(
      const Offset(-30.6, 0.8),
      5.5,
      Paint()
        ..color = const Color(0x66FF3B4E)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Headlight + glow.
    canvas.drawPath(
      Path()
        ..moveTo(25.6, -2.8)
        ..quadraticBezierTo(29.6, -2.6, 31.0, -0.4)
        ..quadraticBezierTo(29.4, 0.6, 26.4, 0.2)
        ..close(),
      Paint()..color = const Color(0xFFFFF6C9),
    );
    canvas.drawCircle(
      const Offset(29.2, -1.2),
      5.0,
      Paint()
        ..color = const Color(0x66FFF1B8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Silencer (exhaust smoke source, rear bottom).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-33.6, 6.0, 6.5, 3.0), const Radius.circular(1.4)),
      Paint()..color = const Color(0xFF8D97A8),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-33.6, 6.0, 6.5, 1.1), const Radius.circular(0.6)),
      Paint()..color = const Color(0xFFC9D2E0),
    );

    // Wheels.
    _drawCarWheel(canvas, const Offset(-17, 8), 8.2, spin, color);
    _drawCarWheel(canvas, const Offset(17, 8), 8.2, spin, color);

    canvas.restore();
  }

  void _drawCarWheel(Canvas canvas, Offset c, double r, double spin, Color accent) {
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0B0E14));
    canvas.drawCircle(
      c,
      r - 0.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF2B323F),
    );
    // Rim.
    canvas.drawCircle(c, r * 0.62, Paint()..color = const Color(0xFFC2CBD9));
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF6B7688),
    );
    // Five rotating spokes.
    final spoke = Paint()
      ..color = const Color(0xFF37414F)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final a = spin + i * math.pi * 2 / 5;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + dir * (r * 0.20),
        c + dir * (r * 0.56),
        spoke,
      );
    }
    // Hub tinted with the racer colour.
    canvas.drawCircle(c, r * 0.18, Paint()..color = accent);
    canvas.drawCircle(
      c,
      r * 0.18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }
}
