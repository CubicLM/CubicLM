part of 'thinking_orb.dart';

class _Dot {
  _Dot(this.x, this.y, this.r, this.ink, this.alpha);
  final double x, y, r, ink, alpha;
}

class _Line {
  _Line(this.x1, this.y1, this.x2, this.y2, this.ink, this.alpha, this.width);
  final double x1, y1, x2, y2, ink, alpha, width;
}

class _Frame {
  final List<_Dot> dots;
  final List<_Line> lines;
  _Frame(this.dots, this.lines);
}

/// Per-state speed multipliers from the reference engine presets
/// (64px hero tier and 20px inline tier).
double _speedFor(OrbState s, double size) {
  final big = size >= 32;
  return switch (s) {
    OrbState.working => big ? 1.885 : 3.9,
    OrbState.searching => big ? 2.015 : 2.665,
    OrbState.solving => big ? 1.82 : 1.95,
    OrbState.listening => big ? 4.388 : 3.998,
    OrbState.connecting => big ? 3.315 : 6.63,
    OrbState.weaving => big ? 1.625 : 2.75,
    OrbState.composing => big ? 2.34 : 3.12,
    OrbState.breathing => big ? 3.24 : 3.78,
    OrbState.shaping => big ? 2.405 : 2.08,
    OrbState.coding => big ? 1.885 : 3.9,
    OrbState.summarizing => big ? 1.625 : 2.75,
  };
}

/// Orthographic camera: yaw → pitch. Returns projector (x,y,z)→(sx, sy, depth).
(double, double, double) Function(double, double, double) _camera(
    double cx, double cy, double scale, double yaw, double pitch) {
  final sy = math.sin(yaw), cyw = math.cos(yaw);
  final sp = math.sin(pitch), cp = math.cos(pitch);
  return (f, v, h) {
    final p = f * cyw + h * sy;
    final yy = -f * sy + h * cyw;
    final g = v * cp - yy * sp;
    final w = v * sp + yy * cp;
    return (cx + p * scale, cy - g * scale, w);
  };
}

_Frame _renderState(OrbState state, double t, double size, bool isDark) {
  switch (state) {
    case OrbState.working:
      return _orbits(t, size);
    case OrbState.searching:
      return _globe(t, size);
    case OrbState.solving:
      return _rubik(t, size);
    case OrbState.listening:
      return _wave(t, size);
    case OrbState.connecting:
      return _web(t, size);
    case OrbState.weaving:
      return _braid(t, size);
    case OrbState.composing:
      return _band(t, size, _bandPreset(size, faceOn: false));
    case OrbState.breathing:
      return _band(t, size, _bandPreset(size, faceOn: true));
    case OrbState.shaping:
      return _morph(t, size);
    case OrbState.coding:
      return _orbits(t, size);
    case OrbState.summarizing:
      return _braid(t, size);
  }
}

// ── Working → "orbits": tilted particle rings with travelling movers ──

_Frame _orbits(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.82;
  final proj = _camera(cx, cy, 1.0, t * 0.12, 0.3);
  final dots = <_Dot>[];
  const rings = 3, ghostsPerRing = 10, moversPerRing = 3;

  for (var p = 0; p < rings; p++) {
    final y = _hash(p.toDouble(), 1.7);
    final g = _hash(p.toDouble(), 5.2);
    final w = _hash(p.toDouble(), 8.9);
    final C = R * (0.45 + 0.52 * y);
    final incl = math.acos(2 * g - 1);
    final phi = w * 2 * math.pi;
    // Ring-plane orthonormal basis.
    final nx = math.sin(incl) * math.cos(phi);
    final ny = math.cos(incl);
    final nz = math.sin(incl) * math.sin(phi);
    var sx = -nz, sy = 0.0, sz = nx;
    final sl = math.sqrt(sx * sx + sz * sz);
    if (sl < 1e-6) {
      sx = 1;
      sz = 0;
    } else {
      sx /= sl;
      sz /= sl;
    }
    // N = normal × S
    final tx = ny * sz - nz * sy;
    final ty = nz * sx - nx * sz;
    final tz = nx * sy - ny * sx;

    // Ghost dots tracing the full ellipse.
    for (var s = 0; s < ghostsPerRing; s++) {
      final Y = s / ghostsPerRing * 2 * math.pi;
      final px = (sx * math.cos(Y) + tx * math.sin(Y)) * C;
      final py = (sy * math.cos(Y) + ty * math.sin(Y)) * C;
      final pz = (sz * math.cos(Y) + tz * math.sin(Y)) * C;
      final (X, py2, depth) = proj(px, py, pz);
      final z = ((pz / C) + 1) / 2;
      dots.add(_Dot(X, py2, 0.9 * i, 0.72, 0.5 * (0.4 + 0.6 * z)));
    }
    // Bright movers travelling along the ring.
    final dirSpeed = (0.25 + 0.55 * w) * (w > 0.5 ? 1.0 : -1.0);
    for (var m = 0; m < moversPerRing; m++) {
      final h2 = _hash(p * 7.0 + m, 3.3);
      final Y = t * dirSpeed + m / moversPerRing * 2 * math.pi + h2 * 6;
      final px = (sx * math.cos(Y) + tx * math.sin(Y)) * C;
      final py = (sy * math.cos(Y) + ty * math.sin(Y)) * C;
      final pz = (sz * math.cos(Y) + tz * math.sin(Y)) * C;
      final (X, py2, depth) = proj(px, py, pz);
      final z = ((pz / C) + 1) / 2;
      dots.add(_Dot(
          X, py2, (1.2 + 1.6 * z) * i, 0.3 - 0.22 * z, 1.0));
    }
  }
  return _Frame(dots, const []);
}

// ── Searching → "globe": lat/lon grid with a gaussian scan belt ──

_Frame _globe(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.82;
  const latRings = 5, lonDensity = 14;
  const scanMul = 4.335, dimBase = 0.45;
  final proj = _camera(cx, cy, 1.0, t * 0.5, 0.4 + 0.06 * math.sin(t * 0.35));
  final dots = <_Dot>[];
  final f = t * (0.5 + (1.7 - 0.5) * scanMul);

  for (var j = 0; j < latRings; j++) {
    final lat = -math.pi / 2 + (j + 1) / (latRings + 1) * math.pi;
    final lonCount = math.max(2, (math.cos(lat).abs() * lonDensity).round());
    for (var k = 0; k < lonCount; k++) {
      final lon = k / lonCount * 2 * math.pi;
      final px = R * math.cos(lat) * math.sin(lon);
      final py = R * math.sin(lat);
      final pz = R * math.cos(lat) * math.cos(lon);
      final (X, Y, depth) = proj(px, py, pz);
      final z = ((pz / R) + 1) / 2;
      final front = math.max(0.0, z * 2 - 1); // front-hemisphere gate
      final N = _angleDiff(lon + t * 0.5, f);
      final D = math.exp(-(N * N) / 0.18) * front;
      dots.add(_Dot(
        X,
        Y,
        (0.6 + 1.7 * z + 1.0 * D) * i,
        0.62 - 0.54 * z,
        dimBase + (1 - dimBase) * math.min(1, D),
      ));
    }
  }
  return _Frame(dots, const []);
}

// ── Solving → "rubik": sphere grid with layer bands scrambling/solving ──

_Frame _rubik(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.82;
  const latRings = 4, lonDensity = 12, moveCount = 14;
  final proj = _camera(cx, cy, 1.0, t * 0.55, 0.35 + 0.1 * math.sin(t * 0.9));
  final dots = <_Dot>[];

  // Move envelope: forward scramble then reverse unwind, then rest.
  const slot = 0.42, pauseAfter = 1.2;
  const cycle = 2 * moveCount * slot + pauseAfter;
  final o = (t % cycle);
  final amounts = List<double>.filled(moveCount, 0.0);
  if (o < 2 * moveCount * slot) {
    final s = (o / slot).floor();
    final f = (o - s * slot) / slot;
    final h = 1 - math.pow(1 - math.min(1, f / 0.7), 3).toDouble();
    if (s < moveCount) {
      for (var p = 0; p < s; p++) {
        amounts[p] = 1;
      }
      amounts[s] = h;
    } else {
      final p = 2 * moveCount - 1 - s;
      for (var y2 = 0; y2 < p; y2++) {
        amounts[y2] = 1;
      }
      if (p < moveCount) amounts[p] = h;
    }
  }

  for (var j = 0; j < latRings; j++) {
    final lat = -math.pi / 2 + (j + 1) / (latRings + 1) * math.pi;
    final lonCount = math.max(2, (math.cos(lat).abs() * lonDensity).round());
    for (var k = 0; k < lonCount; k++) {
      final lon = k / lonCount * 2 * math.pi;
      var px = R * math.cos(lat) * math.sin(lon);
      var py = R * math.sin(lat);
      var pz = R * math.cos(lat) * math.cos(lon);

      // Apply the 14 hash-seeded layer moves (axis, band, ±90°).
      var extraR = 0.0, inkBoost = 0.0;
      for (var m = 0; m < moveCount; m++) {
        final amt = amounts[m];
        if (amt <= 0) continue;
        final axis = (_hash(m.toDouble(), 11.1) * 3).floor();
        final bandSel =
            [-1.0, -0.5, 0.0][(_hash(m.toDouble(), 22.2) * 3).floor()];
        final angle = (math.pi / 2) * amt;
        final coord = axis == 0 ? px : (axis == 1 ? py : pz);
        if ((coord / R - bandSel * 0.66).abs() > 0.34) continue;
        var (a, b) = axis == 0
            ? (py, pz)
            : axis == 1
                ? (px, pz)
                : (px, py);
        final c = math.cos(angle), s2 = math.sin(angle);
        final na = a * c - b * s2;
        final nb = a * s2 + b * c;
        if (axis == 0) {
          py = na;
          pz = nb;
        } else if (axis == 1) {
          px = na;
          pz = nb;
        } else {
          px = na;
          py = nb;
        }
        extraR += 0.3 * amt;
        inkBoost += 0.14 * amt;
      }

      final (X, Y, depth) = proj(px, py, pz);
      final z = ((pz / R) + 1) / 2;
      dots.add(_Dot(X, Y, (0.6 + 1.7 * z + extraR) * i,
          (0.62 - 0.54 * z - inkBoost).clamp(0.0, 1.0), 1.0));
    }
  }
  return _Frame(dots, const []);
}

// ── Listening → "wave": stacked rings with two travelling sine waves ──

_Frame _wave(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.874;
  const rings = 4, lonDensity = 13;
  final proj = _camera(cx, cy, 1.0, t * 0.18, 0.38);
  final dots = <_Dot>[];

  for (var h = 0; h < rings; h++) {
    final w = 0.62 * math.sin(t * 2.1 - h * 0.52) +
        0.38 * math.sin(t * 1.27 + h * 0.83);
    final C = R * (0.88 + 0.105 * w);
    final lat = -math.pi / 2 + (h + 1) / (rings + 1) * math.pi;
    final baseR = math.cos(lat) * C;
    final yOff = math.sin(lat) * C;
    final lonCount = math.max(2, (math.cos(lat).abs() * lonDensity).round());
    for (var k = 0; k < lonCount; k++) {
      final lon = k / lonCount * 2 * math.pi;
      final px = baseR * math.sin(lon);
      final py = yOff;
      final pz = baseR * math.cos(lon);
      final (X, Y, depth) = proj(px, py, pz);
      final z = ((pz / R) + 1) / 2;
      dots.add(_Dot(
        X,
        Y,
        (0.6 + 1.7 * z) * (1 + 0.4 * math.max(0, w)) * i,
        (0.66 - 0.56 * z - 0.1 * math.max(0, w)).clamp(0.0, 1.0),
        1.0,
      ));
    }
  }
  return _Frame(dots, const []);
}

// ── Connecting → "web": fibonacci nodes, proximity lines, signal hops ──

_Frame _web(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.8;
  const nodeCount = 8, thr = 0.72, signals = 1;
  final proj = _camera(cx, cy, 1.0, t * 0.12, 0.32);
  final dots = <_Dot>[];
  final lines = <_Line>[];

  // Node positions with gentle value-noise wobble.
  final nodes = <List<double>>[];
  for (var s = 0; s < nodeCount; s++) {
    final (bx, by, bz) = _fibPoint(s, nodeCount);
    double wob(double seed, double rate) =>
        0.3 * (math.sin(t * rate + seed * 9.0) * 0.5 +
                math.sin(t * rate * 1.7 + seed * 31.0) * 0.5);
    var a = bx + wob(9.0 + s, 0.24);
    var d = by + wob(27.0 + s, 0.21);
    var m = bz + wob(55.0 + s, 0.27);
    final len = math.sqrt(a * a + d * d + m * m);
    a /= len;
    d /= len;
    m /= len;
    nodes.add([a, d, m]);
  }

  // Proximity edges.
  for (var a = 0; a < nodeCount; a++) {
    for (var b = a + 1; b < nodeCount; b++) {
      final dx = nodes[a][0] - nodes[b][0];
      final dy = nodes[a][1] - nodes[b][1];
      final dz = nodes[a][2] - nodes[b][2];
      final dist =
          math.sqrt(dx * dx + dy * dy + dz * dz);
      if (dist >= thr) continue;
      final mid = (nodes[a][2] + nodes[b][2]) / 2;
      final z = ((mid) + 1) / 2;
      final (x1, y1, _) = proj(nodes[a][0] * R, nodes[a][1] * R, nodes[a][2] * R);
      final (x2, y2, _) = proj(nodes[b][0] * R, nodes[b][1] * R, nodes[b][2] * R);
      lines.add(_Line(x1, y1, x2, y2, 0.42,
          (1 - dist / thr) * (0.3 + 0.55 * z), math.max(0.6, 0.8 * i)));
    }
  }

  // Node pulses.
  for (var s = 0; s < nodeCount; s++) {
    final n = nodes[s];
    final k = 1 + 0.25 * math.sin(t * 1.4 + s * 2.7);
    final m = (n[2] + 1) / 2;
    final (X, Y, _) = proj(n[0] * R, n[1] * R, n[2] * R);
    dots.add(_Dot(X, Y, (1.4 + 1.8 * m) * k * i, 0.55 - 0.45 * m, 1.0));
  }

  // Signal pulses hopping between random nodes.
  for (var s = 0; s < signals; s++) {
    final seed = 7.31 + s * 13.7;
    final hop = (t * 0.55 + seed).floorToDouble();
    final prog = _fract(t * 0.55 + seed);
    final a = nodes[(hop * _hash(hop, 3.1) * 97).floor() % nodeCount];
    final b = nodes[(hop * _hash(hop, 8.7) * 57).floor() % nodeCount];
    var x = a[0] + (b[0] - a[0]) * prog;
    var y = a[1] + (b[1] - a[1]) * prog;
    var zc = a[2] + (b[2] - a[2]) * prog;
    final len = math.sqrt(x * x + y * y + zc * zc);
    x /= len;
    y /= len;
    zc /= len;
    final I = ((zc + 1) / 2);
    final (X, Y, _) = proj(x * R, y * R, zc * R);
    dots.add(_Dot(X, Y, (1.4 * 1.5 + 1.8 * I) * i, 0.05, 0.5 + 0.5 * I));
  }

  return _Frame(dots, lines);
}

// ── Weaving → "braid": ghost sphere + three pole-to-pole strands ──

_Frame _braid(double t, double size) {
  final cx = size / 2, cy = size / 2;
  final i = math.pow(size / 300, 0.6).toDouble();
  final R = size / 2 * 0.76;
  const strands = 3, ptsPerStrand = 6, ghostCount = 17, turns = 3;
  final proj = _camera(cx, cy, 1.0, t * 0.4, 0.3);
  final dots = <_Dot>[];

  for (var g = 0; g < ghostCount; g++) {
    final (bx, by, bz) = _fibPoint(g, ghostCount);
    final (X, Y, depth) = proj(bx * R, by * R, bz * R);
    final z = ((by) + 1) / 2;
    dots.add(_Dot(X, Y, 0.8 * i, 0.78, 0.1 + 0.22 * z));
  }

  for (var p = 0; p < strands; p++) {
    final offset = p / strands * 2 * math.pi;
    for (var g = 0; g < ptsPerStrand; g++) {
      final w = (_fract(g / ptsPerStrand + t * 0.045) * 2 - 1) * 0.96;
      final C = math.sqrt(math.max(0, 1 - w * w));
      final poleFade = math.min(1, (1 - w.abs()) / 0.1);
      final az = w * math.pi * turns + offset;
      final d = 1 + 0.075 * math.sin(w * math.pi * turns * 2 + offset * 2 + t * 0.8);
      final px = math.cos(az) * C * d * R;
      final py = w * R * d;
      final pz = math.sin(az) * C * d * R;
      final (X, Y, depth) = proj(px, py, pz);
      final E = ((py / R) + 1) / 2;
      dots.add(_Dot(X, Y, (1.2 + 1.8 * E) * i, 0.55 - 0.45 * E,
          poleFade * (0.45 + 0.55 * E)));
    }
  }
  return _Frame(dots, const []);
}

// ── Composing → "ribbon" / Breathing → "ring" (shared band engine) ──
//
// Faithful port of the reference engine's `bi` renderer with its
// Sp/vp/yp preset resolution (64px and 20px tiers).

