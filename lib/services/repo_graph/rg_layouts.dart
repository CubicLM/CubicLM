part of '../cubic_repo_graph_service.dart';

/// Layout engines (force-like grid, hierarchy, circular, grid, radial) and
/// decorative shape layouts (star/heart/wave/circle/diamond/honeycomb/
/// pyramid/spiral/tree/jet/cat/human). Reimplemented from the reference
/// behaviour with deterministic jitter so re-renders stay stable.
class RgLayouts {
  RgLayouts._();

  static const List<String> layoutIds = [
    'force', 'hierarchy', 'circular', 'grid', 'radial',
  ];
  static const List<String> shapeIds = [
    'auto', 'human', 'jet', 'cat', 'tree', 'star', 'heart', 'wave',
    'circle', 'diamond', 'honeycomb', 'pyramid', 'spiral',
  ];
  static const List<String> edgeStyles = [
    'bezier', 'straight', 'step', 'animated-dots', 'chain',
  ];
  static const List<String> filterIds = [
    'all', 'js', 'css', 'html', 'config', 'tests', 'orphans', 'entry',
  ];
  static const List<String> colorByModes = [
    'type', 'folder', 'depth', 'connections', 'complexity', 'size',
  ];

  static double _jitter(int seed, double amplitude) {
    // Deterministic pseudo-random in [-0.5, 0.5].
    var x = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
    x = (x ^ (x >> 13)) * 1274126177 & 0x7FFFFFFF;
    final f = ((x & 0xFFFF) / 0xFFFF) - 0.5;
    return f * 2 * amplitude;
  }

  /// Compute positions for visible node ids.
  static Map<String, RgPoint> compute(
    List<String> ids,
    List<RgDependency> edges, {
    String layout = 'force',
    String shape = 'auto',
  }) {
    if (ids.isEmpty) return const {};
    if (shape != 'auto') {
      final positions = _shapePositions(shape, ids.length);
      return {for (var i = 0; i < ids.length; i++) ids[i]: positions[i]};
    }
    return switch (layout) {
      'hierarchy' => _hierarchical(ids, edges),
      'circular' => _circular(ids),
      'grid' => _grid(ids),
      'radial' => _radial(ids, edges),
      _ => _force(ids),
    };
  }

  static Map<String, RgPoint> _force(List<String> ids) {
    final cols = math.sqrt(ids.length).ceil();
    return {
      for (var i = 0; i < ids.length; i++)
        ids[i]: RgPoint(
          (i % cols) * 280 + _jitter(i + 1, 25),
          (i ~/ cols) * 140 + _jitter(i + 101, 12),
        ),
    };
  }

  static Map<String, int> _levels(
      List<String> ids, List<RgDependency> edges, {bool forceRoot = false}) {
    final idSet = ids.toSet();
    final incoming = <String, Set<String>>{for (final id in ids) id: {}};
    for (final e in edges) {
      if (idSet.contains(e.source) && idSet.contains(e.target)) {
        incoming[e.target]!.add(e.source);
      }
    }
    final roots = ids.where((id) => incoming[id]!.isEmpty).toList();
    if (roots.isEmpty && forceRoot && ids.isNotEmpty) roots.add(ids.first);
    final levels = <String, int>{};
    for (final r in roots) {
      levels[r] = 0;
    }
    final queue = [...roots];
    var i = 0;
    while (i < queue.length) {
      final current = queue[i++];
      final lvl = levels[current] ?? 0;
      for (final e in edges) {
        if (e.source == current && idSet.contains(e.target) &&
            !levels.containsKey(e.target)) {
          levels[e.target] = lvl + 1;
          queue.add(e.target);
        }
      }
    }
    for (final id in ids) {
      levels.putIfAbsent(id, () => 0);
    }
    return levels;
  }

  static Map<String, RgPoint> _hierarchical(
      List<String> ids, List<RgDependency> edges) {
    final levels = _levels(ids, edges);
    final byLevel = <int, List<String>>{};
    levels.forEach((id, lvl) => (byLevel[lvl] ??= []).add(id));
    final out = <String, RgPoint>{};
    for (final id in ids) {
      final lvl = levels[id] ?? 0;
      final siblings = byLevel[lvl] ?? const [];
      final idx = siblings.indexOf(id);
      out[id] = RgPoint(
        idx * 280 - siblings.length * 140,
        lvl * 170.0,
      );
    }
    return out;
  }

  static Map<String, RgPoint> _circular(List<String> ids) {
    final r = math.max(250.0, ids.length * 32.0);
    return {
      for (var i = 0; i < ids.length; i++)
        ids[i]: RgPoint(
          math.cos(2 * math.pi * i / ids.length - math.pi / 2) * r,
          math.sin(2 * math.pi * i / ids.length - math.pi / 2) * r,
        ),
    };
  }

  static Map<String, RgPoint> _grid(List<String> ids) {
    final cols = math.sqrt(ids.length).ceil();
    return {
      for (var i = 0; i < ids.length; i++)
        ids[i]: RgPoint((i % cols) * 280.0, (i ~/ cols) * 140.0),
    };
  }

  static Map<String, RgPoint> _radial(
      List<String> ids, List<RgDependency> edges) {
    final levels = _levels(ids, edges, forceRoot: true);
    final byLevel = <int, List<String>>{};
    levels.forEach((id, lvl) => (byLevel[lvl] ??= []).add(id));
    final out = <String, RgPoint>{};
    for (final id in ids) {
      final lvl = levels[id] ?? 0;
      final siblings = byLevel[lvl] ?? const [];
      final idx = siblings.indexOf(id);
      if (lvl == 0) {
        out[id] = RgPoint(idx * 200.0, 0);
      } else {
        final r = lvl * 280.0;
        final angle = 2 * math.pi * idx / siblings.length - math.pi / 2;
        out[id] = RgPoint(math.cos(angle) * r, math.sin(angle) * r);
      }
    }
    return out;
  }

  static List<RgPoint> _shapePositions(String shape, int count) {
    final positions = <RgPoint>[];
    switch (shape) {
      case 'star':
        final outerR = math.max(300.0, count * 15.0);
        final innerR = outerR * 0.4;
        for (var i = 0; i < count; i++) {
          final angle = 2 * math.pi * i / count - math.pi / 2;
          final r = i.isEven ? outerR : innerR;
          positions.add(RgPoint(math.cos(angle) * r, math.sin(angle) * r));
        }
        break;
      case 'heart':
        for (var i = 0; i < count; i++) {
          final t = 2 * math.pi * i / count;
          final x = 16 * math.pow(math.sin(t), 3).toDouble();
          final y = -(13 * math.cos(t) -
              5 * math.cos(2 * t) -
              2 * math.cos(3 * t) -
              math.cos(4 * t));
          positions.add(RgPoint(x * 18, y * 18));
        }
        break;
      case 'wave':
        for (var i = 0; i < count; i++) {
          final t = i / count;
          positions.add(RgPoint(
            t * count * 18,
            math.sin(t * math.pi * 6) * 160 + math.cos(t * math.pi * 2) * 40,
          ));
        }
        break;
      case 'circle':
        final r = math.max(200.0, count * 24.0);
        for (var i = 0; i < count; i++) {
          final a = 2 * math.pi * i / count - math.pi / 2;
          positions.add(RgPoint(math.cos(a) * r, math.sin(a) * r));
        }
        break;
      case 'diamond':
        for (var i = 0; i < count; i++) {
          final side = i % 4;
          final t = (i / count * 4) % 1.0;
          const size = 380.0;
          switch (side) {
            case 0:
              positions.add(RgPoint(t * size, -size + t * size));
            case 1:
              positions.add(RgPoint(size - t * size, t * size));
            case 2:
              positions.add(RgPoint(-t * size, size - t * size));
            default:
              positions.add(RgPoint(-size + t * size, -t * size));
          }
        }
        break;
      case 'honeycomb':
        final cols = math.max(1, math.sqrt(count).ceil());
        for (var i = 0; i < count; i++) {
          final row = i ~/ cols;
          final col = i % cols;
          final offsetX = row.isOdd ? 130.0 : 0.0;
          positions.add(RgPoint(col * 260 + offsetX, row * 220.0));
        }
        break;
      case 'pyramid':
        var placed = 0;
        var row = 0;
        while (placed < count) {
          final rowSize = row + 1;
          final width = rowSize * 240.0;
          for (var j = 0; j < rowSize && placed < count; j++) {
            positions.add(RgPoint(j * 240 - width / 2 + 120, row * 150.0));
            placed++;
          }
          row++;
        }
        break;
      case 'spiral':
        for (var i = 0; i < count; i++) {
          final t = i / count;
          final angle = t * math.pi * 6;
          final r = 50 + t * count * 12;
          positions.add(RgPoint(math.cos(angle) * r, math.sin(angle) * r));
        }
        break;
      case 'tree':
        for (var i = 0; i < count; i++) {
          final t = i / count;
          if (t < 0.2) {
            positions.add(RgPoint(0, 600 - t * 2000));
          } else {
            final a = (t - 0.2) * 2 * math.pi * 3;
            final r = (t - 0.2) * count * 16;
            positions.add(RgPoint(
                math.cos(a) * r, -r * 0.6 + math.sin(a) * r * 0.3));
          }
        }
        break;
      case 'jet':
        for (var i = 0; i < count; i++) {
          final t = i / count;
          if (t < 0.1) {
            positions.add(RgPoint(-t * 3000, 0));
          } else if (t < 0.3) {
            positions.add(RgPoint((t - 0.2) * 2000, 0));
          } else if (t < 0.6) {
            final wt = (t - 0.3) / 0.3;
            positions.add(RgPoint(0, (wt - 0.5) * 800));
          } else {
            final tt = (t - 0.6) / 0.4;
            positions.add(RgPoint(tt * 600, (tt - 0.5) * 300));
          }
        }
        break;
      case 'cat':
        for (var i = 0; i < count; i++) {
          final t = i / count;
          if (t < 0.15) {
            final et = t / 0.15;
            positions.add(RgPoint(
                (et < 0.5 ? -100 : 100) + _jitter(i, 20), -200 + et * 50));
          } else if (t < 0.35) {
            final a = ((t - 0.15) / 0.2) * math.pi * 2;
            positions.add(RgPoint(math.cos(a) * 100, math.sin(a) * 80 - 100));
          } else if (t < 0.75) {
            final a = ((t - 0.35) / 0.4) * math.pi * 2;
            positions.add(RgPoint(math.cos(a) * 120, math.sin(a) * 150 + 100));
          } else {
            final tt = (t - 0.75) / 0.25;
            positions.add(RgPoint(
                150 + tt * 200, 200 - math.sin(tt * math.pi) * 100));
          }
        }
        break;
      case 'human':
        final s = math.max(5.0, count * 0.8);
        for (var i = 0; i < count; i++) {
          final t = i / count;
          if (t < 0.1) {
            final a = 2 * math.pi * i / math.max(1, (count * 0.1).ceil());
            positions.add(RgPoint(math.cos(a) * s * 2, math.sin(a) * s * 2));
          } else if (t < 0.5) {
            final row = ((t - 0.1) / 0.05).floor();
            final col = (((t - 0.1) % 0.05) / 0.05);
            positions.add(RgPoint((col - 0.5) * s * 4, s * 5 + row * s));
          } else if (t < 0.7) {
            final armT = (t - 0.5) / 0.2;
            positions.add(RgPoint(
              (armT < 0.5 ? -1 : 1) * (s * 3 + armT * s * 5),
              s * 6 + (armT - 0.5).abs() * s * 3,
            ));
          } else {
            final legT = (t - 0.7) / 0.3;
            positions.add(RgPoint(
              (legT < 0.5 ? -1 : 1) * s * 1.5,
              s * 13 + legT * s * 8,
            ));
          }
        }
        break;
      default:
        final cols = math.sqrt(count).ceil();
        for (var i = 0; i < count; i++) {
          positions.add(RgPoint((i % cols) * 280.0, (i ~/ cols) * 140.0));
        }
    }
    return positions;
  }
}
