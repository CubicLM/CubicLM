part of 'thinking_orb.dart';

class _BandCfg {
  const _BandCfg({
    required this.lanes,
    required this.bandMul,
    required this.segs,
    required this.ghosts,
    required this.rBase,
    required this.rDepth,
    required this.wobMul,
    required this.faceOn,
  });
  final int lanes, segs, ghosts;
  final double bandMul, rBase, rDepth, wobMul;
  final bool faceOn;

  int get bands => math.max(1, (lanes * bandMul).round());
}

_BandCfg _bandPreset(double size, {required bool faceOn}) {
  // Presets derived from the reference: base opts scaled by
  // sqrt(count) for lanes/segs, count for ghosts, size for radii.
  if (size >= 32) {
    return faceOn
        ? const _BandCfg(
            lanes: 3,
            bandMul: 3.627,
            segs: 44,
            ghosts: 0,
            rBase: 1.05160,
            rDepth: 1.62520,
            wobMul: 0.368,
            faceOn: true)
        : const _BandCfg(
            lanes: 3,
            bandMul: 3.9,
            segs: 44,
            ghosts: 38,
            rBase: 0.93500,
            rDepth: 1.44500,
            wobMul: 1.0,
            faceOn: false);
  }
  return faceOn
      ? const _BandCfg(
          lanes: 2,
          bandMul: 3.968,
          segs: 15,
          ghosts: 0,
          rBase: 1.78420,
          rDepth: 2.75740,
          wobMul: 0.565,
          faceOn: true)
      : const _BandCfg(
          lanes: 2,
          bandMul: 4.94,
          segs: 20,
          ghosts: 8,
          rBase: 1.18030,
          rDepth: 1.82410,
          wobMul: 1.0,
          faceOn: false);
}

_Frame _band(double t, double size, _BandCfg c) {
  final f = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.78;
  final dots = <_Dot>[];

  // Outer transform: yaw = t*.1*spin with spin=0 for both presets → a
  // frozen camera tilted 0.3 rad (the animation lives in the waves).
  final proj = _camera(size / 2, size / 2, 1.0, 0.0, 0.3);

  // Ambient ghost sphere.
  for (var g = 0; g < c.ghosts; g++) {
    final (bx, by, bz) = _fibPoint(g, c.ghosts);
    final (X, Y, zW) = proj(bx * R, by * R, bz * R);
    final depth = ((zW / R) + 1) / 2;
    dots.add(_Dot(X, Y, 0.8 * f, 0.78, 0.1 + 0.22 * depth));
  }

  // Ring basis: rotY(p=0) · rotX(y). spin=0 freezes p and y.
  final y = c.faceOn ? -0.3 : 0.55;
  final aY = math.cos(y), dY = math.sin(y);

  final edgeDenom = math.max(1.0, (c.bands - 1) / 2);
  for (var b = 0; b < c.bands; b++) {
    final pe = (b - (c.bands - 1) / 2) * 0.075;
    final edgeFall = (b - (c.bands - 1) / 2).abs() / edgeDenom;

    for (var j = 0; j < c.segs; j++) {
      final theta = j / c.segs * 2 * math.pi;
      final ce = (0.16 * math.sin(theta * 3 - t * 1.7 + b * 0.22) +
              0.07 * math.sin(theta * 5 + t * 1.1)) *
          c.wobMul;

      // faceOn pulses radially and keeps the offset flat; ribbon slides
      // the offset along the ring's normal before renormalizing.
      final double mul, zOff, de;
      if (c.faceOn) {
        mul = 1 + ce;
        zOff = pe;
        de = R / (1 + 0.85 * 0.23 * c.wobMul);
      } else {
        mul = 1;
        zOff = pe + ce;
        de = R;
      }

      final tx = math.cos(theta);
      final ty = aY * math.sin(theta) - dY * zOff;
      final tz = dY * math.sin(theta) + aY * zOff;
      final len =
          math.sqrt(tx * tx + ty * ty + tz * tz).clamp(1e-9, double.infinity);

      final (X, Y, zW) = proj(
          tx / len * de * mul, ty / len * de * mul, tz / len * de * mul);
      final depth = ((zW / R) + 1) / 2;

      dots.add(_Dot(
        X,
        Y,
        (c.rBase + c.rDepth * depth) * (1 - 0.25 * edgeFall) * f,
        (0.52 - 0.44 * depth + 0.18 * edgeFall).clamp(0.0, 1.0),
        0.4 + 0.6 * depth,
      ));
    }
  }
  return _Frame(dots, const []);
}

// ── Shaping → "morph": dots morph circle → triangle → square ──

_Frame _morph(double t, double size) {
  final cx = size / 2, cy = size / 2;
  const dotCount = 18, spread = 1.45;
  final scale = size * 0.5; // shape coords are in unit space (±0.26)
  final dotR = math.max(0.35, 0.021 * 1.35 * spread * size);
  final dots = <_Dot>[];

  List<Offset> shape(int id) {
    if (id == 0) {
      // Circle radius 0.24
      return List.generate(dotCount, (k) {
        final a = -math.pi / 2 + k / dotCount * 2 * math.pi;
        return Offset(math.cos(a) * 0.24, math.sin(a) * 0.24);
      });
    }
    final verts = id == 1
        ? [const Offset(0, -0.26), const Offset(0.24, 0.16), const Offset(-0.24, 0.16)]
        : [
            const Offset(0, -0.2),
            const Offset(0.2, -0.2),
            const Offset(0.2, 0.2),
            const Offset(-0.2, 0.2),
          ];
    // Arc-length-uniform sampling around the closed polyline.
    final pts = <Offset>[];
    final lens = <double>[];
    var total = 0.0;
    for (var k = 0; k < verts.length; k++) {
      final a = verts[k], b = verts[(k + 1) % verts.length];
      final l = (b - a).distance;
      lens.add(l);
      total += l;
    }
    for (var k = 0; k < dotCount; k++) {
      var target = k / dotCount * total;
      for (var seg = 0; seg < verts.length; seg++) {
        if (target <= lens[seg]) {
          final f = lens[seg] == 0 ? 0.0 : target / lens[seg];
          pts.add(Offset(verts[seg].dx +
                  (verts[(seg + 1) % verts.length].dx - verts[seg].dx) * f,
              verts[seg].dy +
                  (verts[(seg + 1) % verts.length].dy - verts[seg].dy) * f));
          break;
        }
        target -= lens[seg];
      }
    }
    return pts;
  }

  const hold = 1.4, morphDur = 0.9, slot = 2.3, cycle = 6.9;
  final u = t % cycle;
  final slotIdx = (u / slot).floor() % 3;
  final slotT = u % slot;
  final from = shape(slotIdx);
  final to = shape((slotIdx + 1) % 3);
  final morphT = slotT < hold
      ? 0.0
      : math
          .min(1, (slotT - hold) / morphDur)
          .clamp(0.0, 1.0)
          .toDouble();
  final eased = morphT * morphT * (3 - 2 * morphT); // smoothstep
  final pulse = 1 + 0.02 * math.sin(u * 3.1);

  for (var k = 0; k < dotCount; k++) {
    final a = from[k % from.length], b = to[k % to.length];
    final x = cx + (a.dx + (b.dx - a.dx) * eased) * spread * scale;
    final y = cy + (a.dy + (b.dy - a.dy) * eased) * spread * scale;
    dots.add(_Dot(x, y, dotR * pulse, 0.0, 1.0)); // ink 0 → pure theme ink
  }
  return _Frame(dots, const []);
}

// ── Painter ──

