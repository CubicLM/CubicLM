part of 'typing_speed_track.dart';

/// Vector sport motorcycle + rider for the bike preset: spoked wheels,
/// engine block, muffler, tank, fairing, windscreen, leaning rider with
/// helmet/visor, plus dust kicked up behind the rear wheel while racing.
/// Local origin = lane centre, facing right.
extension _TrackBike on _TrackPainter {
  void _paintBikeVehicle(Canvas canvas, Offset p, Color color, double spin) {
    canvas.save();
    canvas.translate(p.dx, p.dy);
    final light = Color.lerp(color, Colors.white, 0.36)!;
    final dark = Color.lerp(color, const Color(0xFF05070D), 0.42)!;

    // Dust kicked up behind the rear wheel while racing.
    if (running) {
      for (var i = 0; i < 3; i++) {
        final ph = (t * 1.9 + i / 3) % 1.0;
        canvas.drawCircle(
          Offset(-21 - ph * 15, 12.5 + math.sin(ph * 5 + i) * 1.4 - ph * 3),
          1.9 + ph * 3.0,
          Paint()
            ..color = const Color(0xFFD9B48A)
                .withValues(alpha: (1 - ph) * 0.38),
        );
      }
    }

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 15), width: 50, height: 6),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
    );

    // Wheels.
    _drawBikeWheel(canvas, const Offset(-16, 8), 7.4, spin);
    _drawBikeWheel(canvas, const Offset(17, 8), 7.4, spin);

    // Swingarm + front fork.
    canvas.drawLine(
      const Offset(-16, 8),
      const Offset(-5, 4.6),
      Paint()
        ..color = const Color(0xFF7C8798)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(13.4, 0.4),
      const Offset(17, 8),
      Paint()
        ..color = const Color(0xFFC3CCDA)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Engine block with cooling fins.
    final engRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.6, 2.2, 12.6, 7.4), const Radius.circular(2.2));
    canvas.drawRRect(
      engRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9BA6B8), Color(0xFF4E5768), Color(0xFF2A303C)],
        ).createShader(const Rect.fromLTWH(-5, 2, 13, 8)),
    );
    final fin = Paint()
      ..color = const Color(0xFF1E232D).withValues(alpha: 0.7)
      ..strokeWidth = 0.9;
    for (var y = 3.8; y < 8.8; y += 1.5) {
      canvas.drawLine(Offset(-1.8, y), Offset(5.4, y), fin);
    }
    // Frame downtube.
    canvas.drawLine(
      const Offset(-7, -3.2),
      const Offset(-2.5, 4.0),
      Paint()
        ..color = dark
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Exhaust pipe + muffler (smoke leaves the muffler tip).
    canvas.drawPath(
      Path()
        ..moveTo(0.5, 9.0)
        ..quadraticBezierTo(-8, 11.2, -17, 8.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF7A8596),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-27.5, 5.4, 11, 4.2), const Radius.circular(2.0)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD7DEE9), Color(0xFF8C97A8), Color(0xFF565F6E)],
        ).createShader(const Rect.fromLTWH(-28, 5, 12, 5)),
    );
    canvas.drawCircle(
      const Offset(-27.4, 7.5),
      2.1,
      Paint()..color = const Color(0xFF262B34),
    );

    // Tail section + tail light.
    final tail = Path()
      ..moveTo(-21, -2.6)
      ..lineTo(-10.5, -6.8)
      ..lineTo(-3.5, -6.2)
      ..lineTo(-5.2, -1.6)
      ..lineTo(-17.5, 0.6)
      ..close();
    canvas.drawPath(
      tail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
        ).createShader(const Rect.fromLTRB(-22, -8, -3, 2)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-22.4, -2.4, 3.2, 2.2), const Radius.circular(1.0)),
      Paint()..color = const Color(0xFFFF3B4E),
    );
    canvas.drawCircle(
      const Offset(-21.4, -1.4),
      3.4,
      Paint()
        ..color = const Color(0x44FF3B4E)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    // Fuel tank.
    final tank = Path()
      ..moveTo(-8.5, -5.6)
      ..quadraticBezierTo(-6.0, -11.8, 1.5, -11.2)
      ..quadraticBezierTo(7.0, -10.4, 9.2, -6.4)
      ..lineTo(7.4, -3.4)
      ..quadraticBezierTo(-1.5, -2.4, -8.5, -5.6)
      ..close();
    canvas.drawPath(
      tank,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
        ).createShader(const Rect.fromLTRB(-9, -12, 10, -2)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-4.0, -10.0)
        ..quadraticBezierTo(1.0, -11.0, 5.4, -8.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.6),
    );

    // Front fairing.
    final cowl = Path()
      ..moveTo(6.8, -7.2)
      ..quadraticBezierTo(13.5, -9.4, 18.4, -5.2)
      ..quadraticBezierTo(22.8, -2.0, 21.8, 3.0)
      ..lineTo(16.4, 3.4)
      ..quadraticBezierTo(13.2, -1.2, 6.8, -7.2)
      ..close();
    canvas.drawPath(
      cowl,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
        ).createShader(const Rect.fromLTRB(6, -10, 23, 4)),
    );
    // Windscreen.
    final screen = Path()
      ..moveTo(9.2, -8.6)
      ..quadraticBezierTo(13.8, -13.0, 18.4, -9.6)
      ..lineTo(16.0, -6.4)
      ..quadraticBezierTo(12.6, -8.4, 9.2, -8.6)
      ..close();
    canvas.drawPath(
      screen,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xB8D6EEFF), Color(0x66223F64)],
        ).createShader(const Rect.fromLTRB(9, -13, 19, -6)),
    );
    // Headlight + glow.
    canvas.drawPath(
      Path()
        ..moveTo(19.6, -2.4)
        ..quadraticBezierTo(23.0, -1.2, 22.6, 1.4)
        ..quadraticBezierTo(20.4, 1.2, 18.8, 0.2)
        ..close(),
      Paint()..color = const Color(0xFFFFF4C4),
    );
    canvas.drawCircle(
      const Offset(21.4, -0.4),
      4.6,
      Paint()
        ..color = const Color(0x66FFF1B8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // Soft headlight beam ahead of the fairing.
    const beamRect = Rect.fromLTWH(21.5, -5.5, 25.0, 11.0);
    canvas.drawPath(
      Path()
        ..moveTo(22.0, -0.4)
        ..lineTo(46.5, -5.0)
        ..lineTo(46.5, 4.6)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x3DFFF1B8), Color(0x00FFF1B8)],
        ).createShader(beamRect),
    );
    // Front fender.
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(17, 8), radius: 9.0),
      -2.5,
      1.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = dark,
    );

    // Handlebar + mirror.
    canvas.drawLine(
      const Offset(9.4, -9.8),
      const Offset(13.2, -11.4),
      Paint()
        ..color = const Color(0xFF2A303C)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(13.0, -11.2),
      const Offset(15.6, -14.6),
      Paint()
        ..color = const Color(0xFF2A303C)
        ..strokeWidth = 1.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(14.4, -16.4, 4.4, 2.6), const Radius.circular(1.2)),
      Paint()..color = const Color(0xFF374151),
    );

    // ── Rider (leaning forward over the tank) ────────────────────
    const suit = Color(0xFF232B3D);
    const suitLight = Color(0xFF3A4763);

    // Leg: hip → knee → boot, with a knee pad in the bike colour.
    canvas.drawPath(
      Path()
        ..moveTo(-5.6, -3.4)
        ..lineTo(0.8, 2.6)
        ..lineTo(-2.8, 7.2),
      Paint()
        ..color = suit
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5.6, 6.2, 6.4, 3.0), const Radius.circular(1.4)),
      Paint()..color = const Color(0xFF121722),
    );
    canvas.drawCircle(const Offset(0.9, 2.6), 1.7, Paint()..color = color);

    // Torso.
    final torso = Path()
      ..moveTo(-7.0, -3.8)
      ..quadraticBezierTo(-5.6, -10.6, 1.6, -15.2)
      ..lineTo(5.4, -13.0)
      ..quadraticBezierTo(1.2, -8.4, -1.6, -2.6)
      ..close();
    canvas.drawPath(
      torso,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [suitLight, suit, Color(0xFF141A28)],
        ).createShader(const Rect.fromLTRB(-8, -16, 6, -2)),
    );
    // Back stripe in the bike colour.
    canvas.drawPath(
      Path()
        ..moveTo(-4.6, -8.4)
        ..quadraticBezierTo(-2.4, -12.2, 1.4, -14.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.9),
    );

    // Arm reaching the grip.
    canvas.drawPath(
      Path()
        ..moveTo(3.2, -12.6)
        ..quadraticBezierTo(9.0, -11.6, 12.4, -10.2),
      Paint()
        ..color = suitLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(12.6, -10.2),
      1.9,
      Paint()..color = const Color(0xFF11161F),
    );

    // Helmet (racer-coloured shell, dark visor, highlight).
    const helm = Offset(5.4, -17.0);
    canvas.drawCircle(
      helm,
      5.3,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, color, dark],
        ).createShader(Rect.fromCircle(center: helm, radius: 5.3)),
    );
    final visor = Path()
      ..moveTo(7.4, -19.8)
      ..quadraticBezierTo(10.4, -19.2, 10.6, -16.4)
      ..quadraticBezierTo(9.0, -15.2, 6.8, -15.6)
      ..quadraticBezierTo(8.0, -17.6, 7.4, -19.8)
      ..close();
    canvas.drawPath(
      visor,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA8D8FF), Color(0xFF16233C)],
        ).createShader(const Rect.fromLTRB(6, -20, 11, -15)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: helm, radius: 3.7),
      -2.65,
      1.15,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.62),
    );

    canvas.restore();
  }

  void _drawBikeWheel(Canvas canvas, Offset c, double r, double spin) {
    // Tyre.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..color = const Color(0xFF0C1017),
    );
    // Rim.
    canvas.drawCircle(
      c,
      r - 2.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFC4CDDB),
    );
    // Spokes rotate with the road.
    final spoke = Paint()
      ..color = const Color(0xFF8D98AA)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = spin + i * math.pi / 4;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + dir * 1.2, c + dir * (r - 2.8), spoke);
      canvas.drawLine(c - dir * 1.2, c - dir * (r - 2.8), spoke);
    }
    // Brake disc + hub.
    canvas.drawCircle(
      c,
      r * 0.32,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFF9AA5B5),
    );
    canvas.drawCircle(c, 1.5, Paint()..color = const Color(0xFFD7DEE9));
  }
}
