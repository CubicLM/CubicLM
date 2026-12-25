part of 'typing_speed_track.dart';

/// Environment painters for the race preview. Each preset gets its own
/// layered scene so the vehicle feels at home:
/// * car   — night city highway (moon, skyline windows, street lamps, guardrail)
/// * bike  — sunset mountain trail (snow peaks, pines, grass fringe, dirt ruts)
/// * plane — airfield under open sky (sun, cirrus, cloud bank, tower, runway)
extension _TrackScenes on _TrackPainter {
  /// Cheap deterministic 0..1 noise so layouts never flicker between frames.
  double _hash(int n) {
    final v = math.sin(n * 127.1 + 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  void _paintPlainScene(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = isDark ? const Color(0xFF262624) : const Color(0xFFF0EAE0),
    );
  }

  // ── Car: neon night highway ─────────────────────────────────────

  void _paintNightHighway(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final hy = _horizon(size);

    final skyRect = Rect.fromLTWH(0, 0, w, hy + 20);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF050817),
            Color(0xFF101A3C),
            Color(0xFF2C2A5C),
            Color(0xFF6B3F72),
          ],
          stops: [0.0, 0.38, 0.76, 1.0],
        ).createShader(skyRect),
    );

    // Warm city glow above the horizon.
    canvas.drawCircle(
      Offset(w * 0.62, hy),
      52,
      Paint()
        ..color = const Color(0x55FF9A62)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
    );

    // Stars with a slow twinkle.
    for (var i = 0; i < 38; i++) {
      final x = _wrap(i * 73.7 + (i * i) % 17, w + 8) - 4;
      final y = 4 + (i * 29.3) % (hy * 0.7);
      final tw = 0.5 + 0.5 * math.sin(t * (1.1 + (i % 3) * 0.45) + i * 1.9);
      final r = i % 7 == 0 ? 1.5 : (i % 3 == 0 ? 0.95 : 0.62);
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = const Color(0xFFDCE6FF)
              .withValues(alpha: (0.28 + 0.5 * tw).clamp(0.06, 0.86)),
      );
    }

    // Crescent moon (below the HUD band, clear of the centred overlay).
    final moon = Offset(w * 0.85, hy * 0.56);
    canvas.drawCircle(
      moon,
      16,
      Paint()
        ..color = const Color(0x33FFF3C4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: 8.8)),
      Path()
        ..addOval(Rect.fromCircle(
            center: moon + const Offset(-4.4, -2.4), radius: 7.6)),
    );
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFF3C4));

    // Skyline: two parallax layers of buildings with lit windows.
    _drawSkyline(
      canvas,
      size,
      baseY: hy + 3,
      unit: 26,
      speed: 0.05,
      minH: 24,
      maxH: 56,
      color: const Color(0xFF1A2142),
      windowColor: const Color(0xFFFFD98A),
      pattern: 17,
      offset: 3,
    );
    _drawSkyline(
      canvas,
      size,
      baseY: hy + 3,
      unit: 19,
      speed: 0.10,
      minH: 10,
      maxH: 30,
      color: const Color(0xFF0C1126),
      windowColor: const Color(0xFFFFC873),
      pattern: 13,
      offset: 8,
    );

    // Asphalt.
    final groundRect = Rect.fromLTWH(0, hy + 2, w, h - hy - 2);
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF2C3350),
            Color(0xFF1C2137),
            Color(0xFF10131F),
          ],
          stops: [0.0, 0.45, 1.0],
        ).createShader(groundRect),
    );
    canvas.drawLine(
      Offset(0, hy + 2.4),
      Offset(w, hy + 2.4),
      Paint()
        ..color = const Color(0x66FFB27A)
        ..strokeWidth = 1.2,
    );

    // Street lamps with warm cones of light.
    const lampPeriod = 112.0;
    final lampShift = scroll * 0.3;
    final lampFirst = (lampShift / lampPeriod).floor() - 1;
    for (var k = lampFirst;
        k < lampFirst + (w / lampPeriod).ceil() + 3;
        k++) {
      final x = k * lampPeriod - lampShift + 24;
      const poleTop = 40.0;
      final pole = Paint()
        ..color = const Color(0xFF3D4868)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      // pole rises from the road edge, arm reaches toward the lanes.
      canvas.drawLine(
          Offset(x, hy + 4), Offset(x, hy - poleTop), pole);
      canvas.drawLine(
          Offset(x, hy - poleTop), Offset(x + 11, hy - poleTop - 2), pole);
      // light cone spilling onto the asphalt.
      final coneRect = Rect.fromLTWH(x - 12, hy - poleTop, 44, poleTop + 6);
      final cone = Path()
        ..moveTo(x + 10, hy - poleTop + 1)
        ..lineTo(x + 32, hy + 6)
        ..lineTo(x - 12, hy + 6)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x33FFE9A8),
              Color(0x00FFE9A8),
            ],
          ).createShader(coneRect),
      );
      // lamp head + glow
      canvas.drawCircle(
        Offset(x + 12, hy - poleTop - 1),
        12,
        Paint()
          ..color = const Color(0x55FFE08A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(
        Offset(x + 12, hy - poleTop - 1),
        2.6,
        Paint()..color = const Color(0xFFFFF0B8),
      );
    }

    // Guardrail along the top edge of the lanes.
    final railY = hy + 9;
    final postShift = scroll * 0.6;
    final postFirst = (postShift / 52.0).floor() - 1;
    for (var k = postFirst; k < postFirst + (w / 52.0).ceil() + 3; k++) {
      final x = k * 52.0 - postShift;
      canvas.drawRect(
        Rect.fromLTWH(x, railY - 3, 2.6, 10),
        Paint()..color = const Color(0xFF3D4768),
      );
      canvas.drawCircle(
        Offset(x + 1.3, railY - 1.6),
        1.4,
        Paint()..color = const Color(0xFFFFC46B),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, railY - 4.2, w, 2.4),
      Paint()..color = const Color(0xFF55618C),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, railY - 4.2, w, 0.9),
      Paint()..color = const Color(0xFF9AA8D8),
    );
  }

  void _drawSkyline(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double unit,
    required double speed,
    required double minH,
    required double maxH,
    required Color color,
    required Color windowColor,
    required int pattern,
    required int offset,
  }) {
    final shift = scroll * speed;
    final first = (shift / unit).floor() - 1;
    final last = ((shift + size.width) / unit).ceil() + 1;
    for (var k = first; k <= last; k++) {
      final idx = ((k + offset) % pattern + pattern) % pattern;
      final h = minH + (maxH - minH) * _hash(idx * 7 + 1);
      final gap = 1.4 + 2.4 * _hash(idx * 3 + 11);
      final x = k * unit - shift + gap * 0.5;
      final bw = unit - gap;
      final top = baseY - h;
      canvas.drawRect(
        Rect.fromLTWH(x, top, bw, h + 4),
        Paint()..color = color,
      );
      // Rooftop antenna / water tank detail on some buildings.
      if (_hash(idx + 5) > 0.66) {
        canvas.drawRect(
          Rect.fromLTWH(x + bw * 0.5, top - 7, 1.4, 7),
          Paint()..color = color,
        );
      }
      // Lit windows.
      const ww = 2.0;
      const wh = 3.0;
      const gx = 5.0;
      const gy = 6.6;
      final cols = ((bw - 4) / gx).floor();
      final rows = ((h - 5) / gy).floor();
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          final lit = _hash(idx * 31 + r * 7 + c * 5 + 2);
          if (lit < 0.38) continue;
          canvas.drawRect(
            Rect.fromLTWH(x + 3 + c * gx, top + 4.5 + r * gy, ww, wh),
            Paint()
              ..color = windowColor
                  .withValues(alpha: 0.25 + 0.55 * _hash(idx + r + c * 3)),
          );
        }
      }
    }
  }

  // ── Bike: sunset mountain trail ────────────────────────────────

  void _paintMountainTrail(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final hy = _horizon(size);
    final gy = hy + 12;

    final skyRect = Rect.fromLTWH(0, 0, w, gy + 4);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF203F66),
            Color(0xFF3F6D8E),
            Color(0xFFC98B6B),
            Color(0xFFF7C58F),
          ],
          stops: [0.0, 0.42, 0.78, 1.0],
        ).createShader(skyRect),
    );

    // Warm cloud streaks (drawn first so the sun stays crisp in front).
    for (var i = 0; i < 4; i++) {
      final x =
          _wrap(i * 97.0 + 34 - scroll * (0.04 + i * 0.015), w + 120) - 60;
      final y = 10.0 + i * 11.5;
      final cw = 54.0 + (i % 2) * 26;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, cw, 4.2), const Radius.circular(3)),
        Paint()..color = const Color(0xFFFFE0BE).withValues(alpha: 0.38),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x + cw * 0.24, y + 4.5, cw * 0.62, 3.0),
            const Radius.circular(2)),
        Paint()..color = const Color(0xFFFFEBD2).withValues(alpha: 0.22),
      );
    }

    // Low sun with warm halo (right side, clear of the HUD and overlay).
    final sun = Offset(w * 0.86, hy * 0.62);
    canvas.drawCircle(
      sun,
      44,
      Paint()
        ..color = const Color(0x55FFD489)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );
    canvas.drawCircle(
      sun,
      24,
      Paint()..color = const Color(0x33FFE7B8),
    );
    canvas.drawCircle(sun, 16.5, Paint()..color = const Color(0xE6FFDFA6));
    canvas.drawCircle(sun, 11.0, Paint()..color = const Color(0xFFFFF4DC));

    // Ridges far → near.
    _mountainRidge(
      canvas,
      size,
      baseY: gy - 2,
      amp: 36,
      freq: 62,
      speed: 0.05,
      color: const Color(0xFF7C93AD),
      phase: 0.7,
      snow: true,
    );
    _mountainRidge(
      canvas,
      size,
      baseY: gy + 4,
      amp: 24,
      freq: 44,
      speed: 0.11,
      color: const Color(0xFF4D6F7C),
      phase: 2.3,
    );
    _mountainRidge(
      canvas,
      size,
      baseY: gy + 8,
      amp: 12,
      freq: 33,
      speed: 0.20,
      color: const Color(0xFF31544F),
      phase: 4.4,
    );

    // Dirt trail.
    final groundRect = Rect.fromLTWH(0, gy, w, h - gy);
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF9B6C46),
            Color(0xFF7B5034),
            Color(0xFF472B1C),
          ],
          stops: [0.0, 0.45, 1.0],
        ).createShader(groundRect),
    );
    // Sunlit band right below the tree line.
    final sheenRect = Rect.fromLTWH(0, gy, w, 18);
    canvas.drawRect(
      sheenRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x33FFD9A0), Color(0x00FFD9A0)],
        ).createShader(sheenRect),
    );

    // Pine silhouettes along the horizon.
    const pinePeriod = 42.0;
    final pineShift = scroll * 0.34;
    final pineFirst = (pineShift / pinePeriod).floor() - 1;
    for (var k = pineFirst;
        k < pineFirst + (w / pinePeriod).ceil() + 4;
        k++) {
      final seed = _hash(k * 3 + 1);
      if (seed < 0.22) continue;
      final x = k * pinePeriod - pineShift + (_hash(k + 9) - 0.5) * 12;
      if (x < -20 || x > w + 20) continue;
      _paintPine(canvas, Offset(x, gy + 2), 17.0 + seed * 11.0, seed);
    }

    // Grass fringe + tufts along the trail edge.
    final fringe = Path()..moveTo(0, gy + 4);
    for (var x = 0.0; x <= w + 8; x += 8) {
      fringe.lineTo(x, gy + 1.2 + math.sin((x + scroll * 0.8) / 9.0) * 1.4);
    }
    fringe
      ..lineTo(w, gy + 5.5)
      ..lineTo(0, gy + 5.5)
      ..close();
    canvas.drawPath(fringe, Paint()..color = const Color(0xFF3F6B3C));

    const tuftPeriod = 26.0;
    final tuftShift = scroll * 0.85;
    final tuftFirst = (tuftShift / tuftPeriod).floor() - 1;
    for (var k = tuftFirst;
        k < tuftFirst + (w / tuftPeriod).ceil() + 3;
        k++) {
      final x = k * tuftPeriod - tuftShift;
      final tall = 3.5 + _hash(k) * 3.2;
      final tuft = Path()
        ..moveTo(x - 5, gy + 4.5)
        ..lineTo(x - 2.4, gy - tall)
        ..lineTo(x - 0.2, gy + 1.8)
        ..lineTo(x + 2.6, gy - tall * 0.8)
        ..lineTo(x + 5, gy + 4.5)
        ..close();
      canvas.drawPath(tuft, Paint()..color = const Color(0xFF4A7A44));
    }

    // Pebbles and stones scattered on the dirt.
    for (var i = 0; i < 16; i++) {
      final px = _wrap(i * 59.0 - scroll, w + 40) - 20;
      final py = gy + 20 + _hash(i * 5 + 2) * (h - gy - 26);
      final rw = 2.2 + _hash(i + 4) * 2.8;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(px, py), width: rw * 2.2, height: rw),
        Paint()
          ..color = (i.isEven
                  ? const Color(0xFF3E2718)
                  : const Color(0xFFB98A62))
              .withValues(alpha: 0.35),
      );
    }
  }

  void _mountainRidge(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double amp,
    required double freq,
    required double speed,
    required Color color,
    double phase = 0,
    bool snow = false,
  }) {
    final shift = scroll * speed;
    final pts = <Offset>[];
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final u = x + shift + phase * freq;
      final peak = math.pow(math.sin(u / freq).abs(), 1.35).toDouble();
      final detail = math.sin(u / (freq * 0.36)) * 0.18 +
          math.sin(u / (freq * 0.17)) * 0.08;
      final y = baseY - amp * (peak + detail).clamp(0.0, 1.3);
      pts.add(Offset(x, y));
    }
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);

    if (snow) {
      final cap = Path();
      var open = false;
      final threshold = baseY - amp * 0.62;
      for (final p in pts) {
        if (p.dy < threshold) {
          if (!open) {
            cap.moveTo(p.dx, p.dy + 1.8);
            open = true;
          } else {
            cap.lineTo(p.dx, p.dy + 1.8);
          }
        } else {
          open = false;
        }
      }
      canvas.drawPath(
        cap,
        Paint()
          ..color = const Color(0xFFF3F7FB).withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintPine(Canvas canvas, Offset base, double height, double seed) {
    final trunkH = height * 0.3;
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 1.0, base.dy - trunkH, 2.0, trunkH),
      Paint()..color = const Color(0xFF35261B),
    );
    final top = base.dy - height;
    final bottom = base.dy - trunkH * 0.7;
    final span = bottom - top;
    final color =
        Color.lerp(const Color(0xFF1D3F3A), const Color(0xFF2E5A4A), seed)!;
    for (var layer = 0; layer < 3; layer++) {
      final t0 = top + span * layer * 0.28;
      final t1 = top + span * (0.46 + layer * 0.27);
      final half = 3.6 + layer * 2.6 + seed * 1.4;
      final tri = Path()
        ..moveTo(base.dx, t0)
        ..lineTo(base.dx + half, t1)
        ..lineTo(base.dx - half, t1)
        ..close();
      canvas.drawPath(tri, Paint()..color = color);
    }
  }

  // ── Plane: airfield under open sky ─────────────────────────────

  void _paintAirfieldSky(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final hy = _horizon(size);
    final gy = hy + 4;

    final skyRect = Rect.fromLTWH(0, 0, w, gy + 6);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF082963),
            Color(0xFF1A5CB0),
            Color(0xFF5EA7E6),
            Color(0xFFC6E5FB),
          ],
          stops: [0.0, 0.36, 0.72, 1.0],
        ).createShader(skyRect),
    );

    // Sun (right side, below the HUD and clear of the centred overlay).
    final sun = Offset(w * 0.86, hy * 0.54);
    canvas.drawCircle(
      sun,
      36,
      Paint()
        ..color = const Color(0x66FFF0B8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );
    canvas.drawCircle(
      sun,
      17,
      Paint()..color = const Color(0x44FFE9A8),
    );
    canvas.drawCircle(sun, 11.5, Paint()..color = const Color(0xFFFFF2C4));
    canvas.drawCircle(sun, 9.5, Paint()..color = const Color(0xFFFFFBE6));

    // Cirrus wisps high in the sky.
    for (var i = 0; i < 4; i++) {
      final x = _wrap(i * 118.0 + 20 - scroll * (0.05 + i * 0.02), w + 160) -
          80;
      final y = 24.0 + i * 7.5;
      final cw = 70.0 + (i % 3) * 22;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, cw, 2.6), const Radius.circular(2)),
        Paint()..color = Colors.white.withValues(alpha: 0.20),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x + cw * 0.2, y + 3.0, cw * 0.55, 1.8),
            const Radius.circular(2)),
        Paint()..color = Colors.white.withValues(alpha: 0.11),
      );
    }

    // Mid-sky cumulus (smaller puffs keep the tag/hint row uncluttered).
    final cumulus = <({double xFrac, double yFrac, double r, double speed})>[
      (xFrac: 0.14, yFrac: 0.64, r: 14.0, speed: 0.12),
      (xFrac: 0.43, yFrac: 0.50, r: 11.0, speed: 0.16),
      (xFrac: 0.80, yFrac: 0.58, r: 12.5, speed: 0.20),
    ];
    for (final cloud in cumulus) {
      final x = _wrap(
        w * cloud.xFrac + 60 - scroll * cloud.speed,
        w + 120,
      ) - 60;
      _paintFluffyCloud(
        canvas,
        Offset(x, gy * cloud.yFrac),
        cloud.r,
        0.90,
      );
    }

    // Distant cloud bank resting on the horizon.
    _cloudBank(
      canvas,
      size,
      baseY: gy + 2,
      speed: 0.06,
      radius: 15,
      count: 11,
      color: const Color(0xFFD5E9FA),
      shade: const Color(0xFFA9C7E4),
      seed: 1.0,
    );
    _cloudBank(
      canvas,
      size,
      baseY: gy + 5,
      speed: 0.11,
      radius: 11,
      count: 13,
      color: const Color(0xFFF7FBFF),
      shade: const Color(0xFFC2DAF0),
      seed: 2.4,
    );

    // Airfield ground.
    final groundRect = Rect.fromLTWH(0, gy, w, h - gy);
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF6E9C79),
            Color(0xFF4C7A5E),
            Color(0xFF2E5242),
          ],
          stops: [0.0, 0.5, 1.0],
        ).createShader(groundRect),
    );
    // Warm sunlight grazing the meadow below the horizon.
    final sheenRect = Rect.fromLTWH(0, gy, w, 24);
    canvas.drawRect(
      sheenRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x33FFF3C4), Color(0x00FFF3C4)],
        ).createShader(sheenRect),
    );

    // Taxiway markings sweeping toward the runway.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.10, h - 24)
        ..quadraticBezierTo(w * 0.24, gy + 58, w * 0.36, gy + 10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFD45C).withValues(alpha: 0.55),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.06, h - 24)
        ..quadraticBezierTo(w * 0.21, gy + 56, w * 0.34, gy + 10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.28),
    );

    // Control tower, windsock + hangars along the horizon (slow parallax).
    final wrapSpan = w + 100.0;
    double wrapX(double x) => _wrap(x + 50, wrapSpan) - 50;
    final farShift = scroll * 0.04;
    final towerX = wrapX(w * 0.15 - farShift);
    _paintControlTower(canvas, Offset(towerX, gy + 2));
    _paintWindsock(canvas, Offset(towerX + 17, gy + 2));
    final hangarX1 = wrapX(w * 0.62 - farShift);
    _paintHangar(canvas, Offset(hangarX1, gy + 2), 1.0);
    final hangarX2 = wrapX(w * 0.62 + 47 - farShift);
    _paintHangar(canvas, Offset(hangarX2, gy + 2), 0.78);

    // Main runway strip along the bottom.
    final rwyTop = h - 24.0;
    canvas.drawRect(
      Rect.fromLTWH(0, rwyTop - 2, w, 2),
      Paint()..color = const Color(0xFF243F33).withValues(alpha: 0.8),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, rwyTop, w, 24),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3C4454), Color(0xFF2B313D)],
        ).createShader(Rect.fromLTWH(0, rwyTop, w, 24)),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, rwyTop, w, 1.6),
      Paint()..color = Colors.white.withValues(alpha: 0.75),
    );
    const dashPeriod = 52.0;
    final dashShift = scroll % dashPeriod;
    for (var x = -dashPeriod; x < w + dashPeriod; x += dashPeriod) {
      final dx = x - dashShift;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(dx, rwyTop + 11.5, 24, 3.0),
          const Radius.circular(1.5),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
    // Runway edge lights.
    const lightPeriod = 54.0;
    final lightShift = scroll % lightPeriod;
    for (var x = -lightPeriod; x < w + lightPeriod; x += lightPeriod) {
      final lx = x - lightShift + 18;
      canvas.drawCircle(
        Offset(lx, rwyTop - 2.6),
        4.6,
        Paint()
          ..color = const Color(0x44FFF3B0)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        Offset(lx, rwyTop - 2.6),
        1.7,
        Paint()..color = const Color(0xFFFFF3B0),
      );
    }
  }

  void _paintFluffyCloud(Canvas canvas, Offset c, double r, double alpha) {
    final body = Paint()..color = Colors.white.withValues(alpha: alpha);
    final shade = Paint()
      ..color = const Color(0xFFBBD5EE).withValues(alpha: alpha * 0.62);
    canvas.drawCircle(c + Offset(0, r * 0.24), r * 0.96, shade);
    canvas.drawCircle(c + Offset(-r * 0.85, r * 0.28), r * 0.62, body);
    canvas.drawCircle(c + Offset(r * 0.9, r * 0.3), r * 0.55, body);
    canvas.drawCircle(c + Offset(-r * 0.2, -r * 0.22), r * 0.7, body);
    canvas.drawCircle(c + Offset(r * 0.4, -r * 0.02), r * 0.62, body);
    canvas.drawCircle(c, r * 0.72, body);
  }

  void _cloudBank(
    Canvas canvas,
    Size size, {
    required double baseY,
    required double speed,
    required double radius,
    required int count,
    required Color color,
    required Color shade,
    required double seed,
  }) {
    final span = size.width + 160.0;
    for (var i = 0; i < count; i++) {
      final base = (i / count) * span +
          _hash(i * 7 + (seed * 10).round()) * 26;
      final x = _wrap(base - scroll * speed, span) - 80;
      final r = radius *
          (0.72 + 0.55 * _hash(i * 3 + (seed * 17).round()));
      final y = baseY - r * 0.35;
      final shadePaint = Paint()..color = shade;
      final bodyPaint = Paint()..color = color;
      canvas.drawCircle(Offset(x + r * 0.2, y + r * 0.3), r, shadePaint);
      canvas.drawCircle(Offset(x, y), r, bodyPaint);
      canvas.drawCircle(Offset(x + r * 0.9, y + r * 0.32), r * 0.68, bodyPaint);
      canvas.drawCircle(Offset(x - r * 0.9, y + r * 0.36), r * 0.6, bodyPaint);
      canvas.drawCircle(Offset(x - r * 0.3, y - r * 0.35), r * 0.62, bodyPaint);
    }
  }

  void _paintControlTower(Canvas canvas, Offset base) {
    final body = Paint()..color = const Color(0xFFCBD9E8);
    final shade = Paint()..color = const Color(0xFF93A9BF);
    // shaft
    canvas.drawRect(
        Rect.fromLTWH(base.dx - 2.6, base.dy - 21, 5.2, 21), body);
    canvas.drawRect(
        Rect.fromLTWH(base.dx + 0.8, base.dy - 21, 1.8, 21), shade);
    // cab
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(base.dx - 6.5, base.dy - 27, 13, 6.4),
          const Radius.circular(1.6)),
      body,
    );
    // glass
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 5.2, base.dy - 25.8, 10.4, 3.2),
      Paint()..color = const Color(0xFF2E6FA8),
    );
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 5.2, base.dy - 25.8, 10.4, 1.1),
      Paint()..color = const Color(0xFFB9E0FF).withValues(alpha: 0.7),
    );
    // roof + antenna + beacon
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 7.2, base.dy - 28.4, 14.4, 1.6),
      Paint()..color = const Color(0xFFE3ECF5),
    );
    canvas.drawLine(
      Offset(base.dx, base.dy - 28.4),
      Offset(base.dx, base.dy - 34),
      Paint()
        ..color = const Color(0xFFE3ECF5)
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      Offset(base.dx, base.dy - 34),
      1.5,
      Paint()..color = const Color(0xFFFF5A5F),
    );
  }

  void _paintWindsock(Canvas canvas, Offset base) {
    final poleTop = base.dy - 15;
    canvas.drawLine(
      Offset(base.dx, base.dy),
      Offset(base.dx, poleTop),
      Paint()
        ..color = const Color(0xFF6B7A8E)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    final flutter = math.sin(t * 2.6) * 1.1;
    final sock = Path()
      ..moveTo(base.dx + 0.6, poleTop + 0.4)
      ..lineTo(base.dx + 11.5, poleTop + 2.3 + flutter * 0.5)
      ..lineTo(base.dx + 10.2, poleTop + 5.5 + flutter)
      ..lineTo(base.dx + 0.6, poleTop + 4.2)
      ..close();
    canvas.drawPath(sock, Paint()..color = const Color(0xFFF97316));
    final band = Path()
      ..moveTo(base.dx + 3.4, poleTop + 1.2)
      ..lineTo(base.dx + 6.2, poleTop + 1.75)
      ..lineTo(base.dx + 5.6, poleTop + 4.75)
      ..lineTo(base.dx + 3.0, poleTop + 4.1)
      ..close();
    canvas.drawPath(
      band,
      Paint()..color = const Color(0xFFFFF7ED).withValues(alpha: 0.92),
    );
  }

  void _paintHangar(Canvas canvas, Offset base, double s) {
    final hw = 17.0 * s;
    final hh = 12.0 * s;
    final body = Path()
      ..moveTo(base.dx - hw, base.dy)
      ..lineTo(base.dx - hw, base.dy - hh * 0.62)
      ..quadraticBezierTo(
          base.dx - hw * 0.68, base.dy - hh, base.dx, base.dy - hh)
      ..quadraticBezierTo(
          base.dx + hw * 0.68, base.dy - hh, base.dx + hw, base.dy - hh * 0.62)
      ..lineTo(base.dx + hw, base.dy)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFBACBDC));
    canvas.drawRect(
      Rect.fromLTWH(base.dx - hw * 0.6, base.dy - hh * 0.66, hw * 1.2,
          hh * 0.66),
      Paint()..color = const Color(0xFF546478),
    );
    for (var i = 1; i < 4; i++) {
      final y = base.dy - hh * 0.66 * i / 4;
      canvas.drawLine(
        Offset(base.dx - hw * 0.6, y),
        Offset(base.dx + hw * 0.6, y),
        Paint()
          ..color = const Color(0xFF8093A8)
          ..strokeWidth = 0.8 * s,
      );
    }
  }
}
