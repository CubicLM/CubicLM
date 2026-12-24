import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/design_tokens.dart';

/// Freehand drag box + chart painters for slides.
/// Extracted from views/slide_deck_view.dart.
/// Draggable + scalable overlay box for freehand slide layout.
///
/// - Drag anywhere on the box to move (fractional canvas offsets).
/// - Drag the corner handle to scale content.
/// - State lives locally during the gesture; [onCommit] persists to the
///   slide on every change (plain field writes — no list rebuild, so the
///   drag stays smooth).
class FreeBox extends StatefulWidget {
  final double dx;
  final double dy;
  final double scale;
  final double canvasW;
  final double canvasH;
  final double boxH;
  final Widget Function(BuildContext, double scale) builder;
  final void Function(double dx, double dy, double scale) onCommit;
  /// False in Present mode: boxes render statically (no drag, no handles).
  final bool enabled;
  /// Tap (without drag) on the box — used to open the slide editor so
  /// preview text is actually editable in free-layout mode.
  final VoidCallback? onTap;

  const FreeBox({
    super.key,
    required this.dx,
    required this.dy,
    required this.scale,
    required this.canvasW,
    required this.canvasH,
    required this.builder,
    required this.onCommit,
    this.boxH = 0,
    this.enabled = true,
    this.onTap,
  });

  @override
  State<FreeBox> createState() => FreeBoxState();
}

class FreeBoxState extends State<FreeBox> {
  late double _dx;
  late double _dy;
  late double _scale;

  @override
  void initState() {
    super.initState();
    _dx = widget.dx;
    _dy = widget.dy;
    _scale = widget.scale.clamp(0.5, 2.5);
  }

  void _commit() => widget.onCommit(_dx, _dy, _scale);

  @override
  Widget build(BuildContext context) {
    const widthFrac = 0.86;
    final w = widget.canvasW * widthFrac;
    final left = (_dx * widget.canvasW).clamp(0.0, widget.canvasW - w);
    final top = (_dy * widget.canvasH).clamp(0.0, widget.canvasH - 30);
    return Positioned(
      left: left,
      top: top,
      width: w,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.enabled ? widget.onTap : null,
        onPanUpdate: widget.enabled
            ? (d) {
                setState(() {
                  var newX =
                      (_dx * widget.canvasW + d.delta.dx) / widget.canvasW;
                  var newY =
                      (_dy * widget.canvasH + d.delta.dy) / widget.canvasH;

                  // Snap to 5% grid
                  newX = (newX * 20).round() / 20.0;
                  newY = (newY * 20).round() / 20.0;

                  _dx = newX.clamp(0.0, 1.0 - widthFrac);
                  _dy = newY.clamp(0.0, 0.95);
                });
                _commit();
              }
            : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: widget.enabled
                ? Border.all(
                    color: Dt.accent.withValues(alpha: 0.55),
                    width: 1,
                  )
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.all(5),
                child: widget.boxH > 0
                    ? SizedBox(
                        height: widget.boxH * _scale,
                        width: double.infinity,
                        child: widget.builder(context, _scale),
                      )
                    : widget.builder(context, _scale),
              ),
              if (widget.enabled)
                Positioned(
                  right: -11,
                  bottom: -11,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      setState(() {
                        _scale = (_scale + d.delta.dx / 120).clamp(0.5, 2.5);
                      });
                      _commit();
                    },
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Dt.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.open_in_full_rounded,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws a donut chart for the chart layout.
class DonutPainter extends CustomPainter {
  final List<double> values;
  final double total;
  final List<Color> colors;
  DonutPainter(this.values, this.total, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    double start = -3.14159 / 2;
    for (var i = 0; i < values.length && i < 6; i++) {
      final sweep = total > 0 ? (values[i] / total) * 3.14159 * 2 : 0.0;
      paint.color = colors[i % colors.length];
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start,
          sweep.toDouble(), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Draws a line chart with dots and area fill for the chart layout.
class LineChartPainter extends CustomPainter {
  final List<Offset> points;
  final List<Map<String, String>> items;
  final List<double> nums;
  final Color? line;
  LineChartPainter(this.points, this.items, this.nums, [this.line]);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final lineColor = line ?? Dt.accent;
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;
    final areaPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    // Draw area fill
    final areaPath = Path()..moveTo(points.first.dx, size.height);
    for (final p in points) {
      areaPath.lineTo(p.dx, p.dy);
    }
    areaPath.lineTo(points.last.dx, size.height);
    areaPath.close();
    canvas.drawPath(areaPath, areaPaint);

    // Draw line
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(linePath, linePaint);

    // Draw dots + labels
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 4, dotPaint);
      // Value above dot
      tp.text = TextSpan(
          text: items[i]['value'] ?? '',
          style: TextStyle(
              fontSize: 9, fontWeight: FontWeight.w700, color: Dt.accent));
      tp.layout();
      tp.paint(canvas, Offset(points[i].dx - tp.width / 2, points[i].dy - 16));
      // Label below x-axis
      tp.text = TextSpan(
          text: items[i]['label'] ?? '',
          style: const TextStyle(fontSize: 8.5, color: Color(0xFFB0ADA6)));
      tp.layout();
      tp.paint(canvas, Offset(points[i].dx - tp.width / 2, size.height - 12));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Real (subset) Mermaid flowchart renderer: parses `A[Label] --> B{?}`
/// chains, sequence arrows and `---` links, layers nodes topologically
/// and draws boxes/diamonds with labeled arrows. (The previous painter
/// drew one hardcoded diagram regardless of the source.)
class DiagramPainter extends CustomPainter {
  final String mermaid;
  final bool isDark;
  DiagramPainter(this.mermaid, this.isDark);

  static final _arrowRe =
      RegExp(r'\s*(?:-->|==>|---|-\.->|->>|--x)\s*(?:\|([^|]*)\|)?\s*');
  static final _nodeRe = RegExp(
      r'^\s*([\w-]+)\s*(?:[\[\(\{]([^\]\)\}]+)[\]\)\}]|(.*))?$');

  ({Map<String, String> labels, Set<String> diamonds, List<(String, String, String)> edges}) _parse() {
    final labels = <String, String>{};
    final diamonds = <String>{};
    final edges = <(String, String, String)>[];

    void note(String token) {
      final m = _nodeRe.firstMatch(token.trim());
      if (m == null) return;
      final id = m.group(1)!;
      final label = (m.group(2) ?? m.group(3) ?? id).trim();
      labels[id] = label.isEmpty ? id : label;
      if (token.contains('{')) diamonds.add(id);
    }

    for (final rawLine in mermaid.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('%%')) continue;
      final lower = line.toLowerCase();
      if (lower.startsWith('flowchart') ||
          lower.startsWith('graph ') ||
          lower.startsWith('sequencediagram') ||
          lower.startsWith('mindmap') ||
          lower.startsWith('statediagram')) {
        continue;
      }
      // Sequence style: A->>B: message
      final seq = RegExp(r'^([\w-]+)\s*(?:->>|-->>|->)\s*([\w-]+)\s*:?\s*(.*)$')
          .firstMatch(line);
      if (seq != null && !line.contains('[')) {
        final a = seq.group(1)!, b = seq.group(2)!;
        labels.putIfAbsent(a, () => a);
        labels.putIfAbsent(b, () => b);
        edges.add((a, b, seq.group(3)?.trim() ?? ''));
        continue;
      }
      final parts = line.split(_arrowRe);
      final arrowLabels = _arrowRe
          .allMatches(line)
          .map((m) => (m.group(1) ?? '').trim())
          .toList();
      if (parts.length < 2) {
        note(line);
        continue;
      }
      for (var i = 0; i + 1 < parts.length; i++) {
        note(parts[i]);
        note(parts[i + 1]);
        final ma = _nodeRe.firstMatch(parts[i].trim());
        final mb = _nodeRe.firstMatch(parts[i + 1].trim());
        if (ma == null || mb == null) continue;
        edges.add((
          ma.group(1)!,
          mb.group(1)!,
          i < arrowLabels.length ? arrowLabels[i] : '',
        ));
      }
    }
    return (labels: labels, diamonds: diamonds, edges: edges);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final parsed = _parse();
    final labels = parsed.labels;
    if (labels.isEmpty) return;
    final stroke = Paint()
      ..color = Dt.accent
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    final fill = Paint()
      ..color = Dt.accent.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    final labelColor = isDark ? Colors.white : Colors.black;

    // Longest-path layering (bounded iterations; cycles settle).
    final layer = <String, int>{for (final id in labels.keys) id: 0};
    for (var iter = 0; iter < labels.length; iter++) {
      var moved = false;
      for (final (a, b, _) in parsed.edges) {
        if ((layer[b] ?? 0) < (layer[a] ?? 0) + 1) {
          layer[b] = (layer[a] ?? 0) + 1;
          moved = true;
        }
      }
      if (!moved) break;
    }
    final maxLayer = layer.values.fold<int>(0, (a, b) => a > b ? a : b);
    final byLayer = <int, List<String>>{};
    for (final e in layer.entries) {
      byLayer.putIfAbsent(e.value, () => []).add(e.key);
    }
    for (final list in byLayer.values) {
      list.sort();
    }
    const boxW = 96.0;
    const boxH = 36.0;
    final rowH = maxLayer == 0 ? size.height : size.height / (maxLayer + 1);
    final pos = <String, Offset>{};
    byLayer.forEach((lvl, ids) {
      final y = rowH * (lvl + 0.5);
      for (var i = 0; i < ids.length; i++) {
        final x = size.width * (i + 1) / (ids.length + 1);
        pos[ids[i]] = Offset(x, y);
      }
    });

    void arrow(Offset a, Offset b) {
      canvas.drawLine(a, b, stroke);
      final dir = b - a;
      final len = dir.distance;
      if (len < 1) return;
      final unit = dir / len;
      const ah = 7.0;
      final tip = b;
      final p1 = tip - unit * ah + Offset(-unit.dy, unit.dx) * (ah * 0.45);
      final p2 = tip - unit * ah - Offset(-unit.dy, unit.dx) * (ah * 0.45);
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = Dt.accent);
    }

    for (final (a, b, label) in parsed.edges) {
      final pa = pos[a], pb = pos[b];
      if (pa == null || pb == null) continue;
      arrow(pa + const Offset(0, boxH / 2), pb - const Offset(0, boxH / 2));
      if (label.isNotEmpty) {
        tp.text = TextSpan(
            text: label,
            style: TextStyle(fontSize: 8, color: labelColor));
        tp.layout(maxWidth: 80);
        final mid = (pa + pb) / 2;
        tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - 6));
      }
    }

    pos.forEach((id, center) {
      final diamond = parsed.diamonds.contains(id);
      if (diamond) {
        final path = Path()
          ..moveTo(center.dx, center.dy - boxH / 2)
          ..lineTo(center.dx + boxW / 2, center.dy)
          ..lineTo(center.dx, center.dy + boxH / 2)
          ..lineTo(center.dx - boxW / 2, center.dy)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      } else {
        final rect = Rect.fromCenter(center: center, width: boxW, height: boxH);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, stroke);
      }
      tp.text = TextSpan(
        text: labels[id] ?? id,
        style: TextStyle(
            fontSize: 10, fontWeight: FontWeight.bold, color: labelColor),
      );
      tp.layout(maxWidth: boxW - 10);
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
    });
  }

  @override
  bool shouldRepaint(covariant DiagramPainter oldDelegate) =>
      oldDelegate.mermaid != mermaid || oldDelegate.isDark != isDark;
}

/// Per-element entry animation for Present mode (and tap-to-preview in
/// the editor): fade / slideUp / zoom with a stagger delay. [enabled]
/// false renders the child instantly (editor canvas stays calm).
class Entrance extends StatefulWidget {
  final String anim; // none | fade | slideUp | zoom
  final int delayMs;
  final bool enabled;
  final Widget child;
  const Entrance({
    super.key,
    required this.anim,
    required this.child,
    this.delayMs = 0,
    this.enabled = true,
  });

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(Entrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.anim != widget.anim || oldWidget.delayMs != widget.delayMs) {
      _play();
    }
  }

  void _play() {
    if (!widget.enabled || widget.anim == 'none') {
      _ctrl.value = 1;
      return;
    }
    _ctrl.value = 0;
    Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.anim == 'none') return widget.child;
    return AnimatedBuilder(
      animation: _ctrl.view,
      builder: (_, child) {
        final t = Curves.easeOutCubic.transform(_ctrl.value);
        Widget shaped = child!;
        switch (widget.anim) {
          case 'slideUp':
            shaped = Opacity(
              opacity: t,
              child: Transform.translate(
                  offset: Offset(0, (1 - t) * 22), child: shaped),
            );
          case 'zoom':
            shaped = Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.92 + 0.08 * t, child: shaped),
            );
          default: // fade
            shaped = Opacity(opacity: t, child: shaped);
        }
        return shaped;
      },
      child: widget.child,
    );
  }
}

/// Decorative shape kinds insertable from the shape picker.
const kSlideShapeKinds = [
  'rect', 'circle', 'triangle', 'diamond', 'star', 'arrow', 'hexagon',
];

/// Paints one picker shape (kind/color) as a filled badge.
class ShapeBadge extends StatelessWidget {
  final String kind;
  final Color color;
  final double size;
  const ShapeBadge({
    super.key,
    required this.kind,
    required this.color,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ShapePainter(kind, color)),
      );
}

class _ShapePainter extends CustomPainter {
  final String kind;
  final Color color;
  _ShapePainter(this.kind, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width, h = size.height;
    switch (kind) {
      case 'circle':
        canvas.drawOval(
            Rect.fromLTWH(0, 0, w, h), paint);
      case 'triangle':
        final p = Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(p, paint);
      case 'diamond':
        final p = Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h / 2)
          ..lineTo(w / 2, h)
          ..lineTo(0, h / 2)
          ..close();
        canvas.drawPath(p, paint);
      case 'star':
        final p = Path();
        final cx = w / 2, cy = h / 2;
        final outer = w / 2, inner = outer * 0.45;
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? outer : inner;
          final a = -3.14159265 / 2 + i * 3.14159265 / 5;
          final x = cx + r * math.cos(a), y = cy + r * math.sin(a);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, paint);
      case 'arrow':
        final p = Path()
          ..moveTo(0, h * 0.35)
          ..lineTo(w * 0.6, h * 0.35)
          ..lineTo(w * 0.6, h * 0.1)
          ..lineTo(w, h * 0.5)
          ..lineTo(w * 0.6, h * 0.9)
          ..lineTo(w * 0.6, h * 0.65)
          ..lineTo(0, h * 0.65)
          ..close();
        canvas.drawPath(p, paint);
      case 'hexagon':
        final p = Path();
        for (var i = 0; i < 6; i++) {
          final a = i * 3.14159265 / 3;
          final x = w / 2 + (w / 2) * math.cos(a);
          final y = h / 2 + (h / 2) * math.sin(a);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, paint);
      default: // rect
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(0, 0, w, h), const Radius.circular(4)),
            paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

/// Drop-in Mermaid flowchart widget (height follows the layer count).
class MermaidChart extends StatelessWidget {
  final String source;
  final bool isDark;
  const MermaidChart({super.key, required this.source, this.isDark = true});

  @override
  Widget build(BuildContext context) {
    final lines = source
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.trim().startsWith('%%'))
        .length;
    final h = (lines * 26.0).clamp(110.0, 340.0);
    return SizedBox(
      height: h,
      width: double.infinity,
      child: CustomPaint(painter: DiagramPainter(source, isDark)),
    );
  }
}
