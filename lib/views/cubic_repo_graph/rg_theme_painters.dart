part of '../cubic_repo_graph_view.dart';

// ── Graph constants ──────────────────────────────────────────────────────

const double rgNodeWidth = 220;
const double rgNodeHeight = 74;

class RgTheme {
  final String id;
  final String label;
  final Color background;
  final Color surface;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final bool isDark;
  const RgTheme({
    required this.id,
    required this.label,
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.isDark,
  });
}

const List<RgTheme> rgThemes = [
  // Placeholder colours; the live 'app' theme is resolved from the app
  // Theme/colorScheme in _effectiveTheme() at runtime.
  RgTheme(
      id: 'app', label: 'Follow App', background: Color(0xFFF8F4ED),
      surface: Color(0xFFFBF9F4), border: Color(0xFFDDD2BD),
      text: Color(0xFF2D2520), muted: Color(0xFF8A7E72), accent: Color(0xFFD97757), isDark: false),
  RgTheme(
      id: 'dark', label: 'Classic Dark', background: Color(0xFF0A0A0A),
      surface: Color(0xFF151515), border: Color(0xFF2E2E2E),
      text: Color(0xFFF5F5F5), muted: Color(0xFF9A9A9A), accent: Color(0xFFFF4D00), isDark: true),
  RgTheme(
      id: 'light', label: 'Paper Light', background: Color(0xFFF9F9F9),
      surface: Color(0xFFFFFFFF), border: Color(0xFFD8D8D8),
      text: Color(0xFF151515), muted: Color(0xFF6B6B6B), accent: Color(0xFFFF4D00), isDark: false),
  RgTheme(
      id: 'neon', label: 'Neon Pink', background: Color(0xFF1A0016),
      surface: Color(0xFF260022), border: Color(0xFFFF33CC),
      text: Color(0xFFFFE6FA), muted: Color(0xFFCC88BB), accent: Color(0xFFFF00FF), isDark: true),
  RgTheme(
      id: 'blueprint', label: 'CAD Blueprint', background: Color(0xFF1B2B44),
      surface: Color(0xFF213759), border: Color(0xFF4C7FB8),
      text: Color(0xFFE6F2FF), muted: Color(0xFF9AB8DD), accent: Color(0xFF6FD3FF), isDark: true),
  RgTheme(
      id: 'pastel', label: 'Soft Pastel', background: Color(0xFFFADADD),
      surface: Color(0xFFFFFFFF), border: Color(0xFFE8B4BC),
      text: Color(0xFF4A2C34), muted: Color(0xFF8E6A73), accent: Color(0xFFE879A6), isDark: false),
  RgTheme(
      id: 'blood', label: 'Crimson Blood', background: Color(0xFF1A0000),
      surface: Color(0xFF260404), border: Color(0xFF6E1515),
      text: Color(0xFFFFE5E5), muted: Color(0xFFC98A8A), accent: Color(0xFFFF3333), isDark: true),
  RgTheme(
      id: 'forest', label: 'Deep Forest', background: Color(0xFF0A1A0A),
      surface: Color(0xFF112411), border: Color(0xFF2E5B2E),
      text: Color(0xFFE8F5E8), muted: Color(0xFF8FB08F), accent: Color(0xFF4ADE80), isDark: true),
  RgTheme(
      id: 'sunset', label: 'Solar Sunset', background: Color(0xFF1C0A00),
      surface: Color(0xFF2A1205), border: Color(0xFF8A3B12),
      text: Color(0xFFFFF0E0), muted: Color(0xFFD9A678), accent: Color(0xFFFF4500), isDark: true),
  RgTheme(
      id: 'electric', label: 'High Voltage', background: Color(0xFF141400),
      surface: Color(0xFF1F1F08), border: Color(0xFF6B6B1F),
      text: Color(0xFFFFFFE0), muted: Color(0xFFC9C97A), accent: Color(0xFFFFFF00), isDark: true),
  RgTheme(
      id: 'midnight', label: 'Deep Midnight', background: Color(0xFF0B0B2A),
      surface: Color(0xFF141440), border: Color(0xFF35358A),
      text: Color(0xFFE8E8FF), muted: Color(0xFF9A9AD0), accent: Color(0xFF7B7BFF), isDark: true),
  RgTheme(
      id: 'matrix', label: 'Bio Hazard', background: Color(0xFF000A00),
      surface: Color(0xFF062006), border: Color(0xFF1E7A1E),
      text: Color(0xFFDFFFDF), muted: Color(0xFF7FBF7F), accent: Color(0xFF00FF41), isDark: true),
  RgTheme(
      id: 'cyber', label: 'Cyber Punk', background: Color(0xFF0D0020),
      surface: Color(0xFF180633), border: Color(0xFF6B2BB5),
      text: Color(0xFFFFE8FF), muted: Color(0xFFC08ADB), accent: Color(0xFFFF00A0), isDark: true),
  RgTheme(
      id: 'drift', label: 'Asphalt Drift', background: Color(0xFF161616),
      surface: Color(0xFF1F1F1F), border: Color(0xFF5A1F1F),
      text: Color(0xFFF2F2F2), muted: Color(0xFFA6A6A6), accent: Color(0xFFE30000), isDark: true),
  RgTheme(
      id: 'arctic', label: 'Polar Arctic', background: Color(0xFFEAF7FF),
      surface: Color(0xFFFFFFFF), border: Color(0xFFA9D4EE),
      text: Color(0xFF0C2A3D), muted: Color(0xFF5B7F96), accent: Color(0xFF0091D5), isDark: false),
  RgTheme(
      id: 'desert', label: 'Gold Desert', background: Color(0xFFF7F0DC),
      surface: Color(0xFFFFFBF0), border: Color(0xFFD8C08A),
      text: Color(0xFF3B3012), muted: Color(0xFF8A7A4B), accent: Color(0xFFB8860B), isDark: false),
  RgTheme(
      id: 'lava', label: 'Volcanic Lava', background: Color(0xFF140400),
      surface: Color(0xFF230800), border: Color(0xFF7A2A0A),
      text: Color(0xFFFFEFE5), muted: Color(0xFFD69A7A), accent: Color(0xFFFF2400), isDark: true),
  RgTheme(
      id: 'void', label: 'Absolute Void', background: Color(0xFF000000),
      surface: Color(0xFF0B0B0B), border: Color(0xFF333333),
      text: Color(0xFFFFFFFF), muted: Color(0xFF9E9E9E), accent: Color(0xFFFFFFFF), isDark: true),
];

RgTheme rgThemeById(String id) =>
    rgThemes.firstWhere((t) => t.id == id, orElse: () => rgThemes.first);

// ── Graph painter ────────────────────────────────────────────────────────

class _RepoGraphPainter extends CustomPainter {
  final RgProjectData project;
  final RgDerived derived;
  final Map<String, RgPoint> positions;
  final List<RgDependency> edges;
  final RgTheme theme;
  final String colorBy;
  final String edgeStyle;
  final double edgeOpacity;
  final double edgeThickness;
  final String bgPattern;
  final String? selectedNode;
  final Set<String> connected;
  final double phase;

  _RepoGraphPainter({
    required this.project,
    required this.derived,
    required this.positions,
    required this.edges,
    required this.theme,
    required this.colorBy,
    required this.edgeStyle,
    required this.edgeOpacity,
    required this.edgeThickness,
    required this.bgPattern,
    required this.selectedNode,
    required this.connected,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintBackground(canvas, size);
    _paintEdges(canvas);
    _paintNodes(canvas);
  }

  // ── background ─────────────────────────────────────────────────────
  void _paintBackground(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = theme.background);
    if (bgPattern == 'none' || bgPattern == 'solid') {
      if (bgPattern == 'solid') {
        final glow = Paint()
          ..shader = ui.Gradient.radial(
            Offset(size.width * 0.7, size.height * 0.2),
            size.shortestSide * 0.9,
            [
              theme.accent.withValues(alpha: 0.08),
              theme.accent.withValues(alpha: 0.0),
            ],
          );
        canvas.drawRect(Offset.zero & size, glow);
      }
      return;
    }
    final linePaint = Paint()
      ..color = theme.muted.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    const step = 34.0;
    if (bgPattern == 'dots') {
      final dot = Paint()..color = theme.muted.withValues(alpha: 0.22);
      for (var x = 0.0; x < size.width; x += step) {
        for (var y = 0.0; y < size.height; y += step) {
          canvas.drawCircle(Offset(x, y), 1.1, dot);
        }
      }
    } else if (bgPattern == 'lines') {
      for (var x = 0.0; x < size.width; x += step * 2) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
      }
      for (var y = 0.0; y < size.height; y += step * 2) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      }
    } else if (bgPattern == 'cross') {
      final cross = Paint()
        ..color = theme.muted.withValues(alpha: 0.20)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += step * 2) {
        for (var y = 0.0; y < size.height; y += step * 2) {
          canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), cross);
          canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), cross);
        }
      }
    } else if (bgPattern == 'hex') {
      final hex = Paint()
        ..color = theme.muted.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      const r = 22.0;
      final h = math.sqrt(3) * r;
      for (var row = 0; row * h * 0.5 < size.height + h; row++) {
        for (var col = 0; col * r * 3 < size.width + r * 2; col++) {
          final cx = col * r * 3 + (row.isOdd ? r * 1.5 : 0);
          final cy = row * h * 0.5;
          final path = Path();
          for (var i = 0; i < 6; i++) {
            final a = math.pi / 3 * i;
            final px = cx + r * math.cos(a);
            final py = cy + r * math.sin(a);
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, hex);
        }
      }
    }
  }

  // ── edges ──────────────────────────────────────────────────────────
  void _paintEdges(Canvas canvas) {
    for (final d in edges) {
      final a = positions[d.source];
      final b = positions[d.target];
      if (a == null || b == null) continue;
      final from = Offset(a.x + rgNodeWidth / 2, a.y + rgNodeHeight);
      final to = Offset(b.x + rgNodeWidth / 2, b.y);
      final highlighted = selectedNode != null &&
          (d.source == selectedNode || d.target == selectedNode);
      final baseColor = d.type == RgDepType.html
          ? (theme.isDark ? const Color(0xFFF97316) : const Color(0xFFC2410C))
          : d.type == RgDepType.css
              ? (theme.isDark ? const Color(0xFF3B82F6) : const Color(0xFF1D4ED8))
              : theme.isDark
                  ? const Color(0xFF8B5CF6)
                  : const Color(0xFF6D28D9);
      final color = highlighted ? theme.accent : baseColor;
      final opacity = selectedNode != null
          ? (highlighted ? 1.0 : 0.08)
          : edgeOpacity.clamp(0.05, 1.0);
      final width = highlighted ? edgeThickness + 1 : edgeThickness;
      final path = _edgePath(from, to, edgeStyle);

      if (edgeStyle == 'chain') {
        final outer = Paint()
          ..color = color.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 2
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, outer);
        final inner = Paint()
          ..color = Color(theme.isDark ? 0xFF0A0A0A : 0xFFF9F9F9)
              .withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 0.9
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, inner);
        final core = Paint()
          ..color = theme.accent.withValues(alpha: opacity * 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        canvas.drawPath(path, core);
      } else if (edgeStyle == 'animated-dots') {
        final dash = Paint()
          ..color = color.withValues(alpha: opacity * 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width;
        canvas.drawPath(path, dash);
        // Moving packets.
        final metrics = path.computeMetrics().toList();
        for (final metric in metrics) {
          for (var k = 0; k < 3; k++) {
            final t = (phase + k / 3) % 1.0;
            final tangent = metric.getTangentForOffset(metric.length * t);
            if (tangent == null) continue;
            canvas.drawCircle(
              tangent.position,
              math.max(2.0, width + 1),
              Paint()..color = color.withValues(alpha: opacity),
            );
          }
        }
      } else {
        final paint = Paint()
          ..color = color.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, paint);
      }
    }
  }

  Path _edgePath(Offset from, Offset to, String style) {
    final path = Path();
    if (style == 'straight' || style == 'chain') {
      path.moveTo(from.dx, from.dy);
      path.lineTo(to.dx, to.dy);
      return path;
    }
    if (style == 'step') {
      final midY = (from.dy + to.dy) / 2;
      path.moveTo(from.dx, from.dy);
      path.lineTo(from.dx, midY);
      path.lineTo(to.dx, midY);
      path.lineTo(to.dx, to.dy);
      return path;
    }
    // Bezier curve with vertical control points.
    final dy = (to.dy - from.dy).abs().clamp(40.0, 260.0);
    path.moveTo(from.dx, from.dy);
    path.cubicTo(
      from.dx,
      from.dy + dy * (to.dy >= from.dy ? 0.5 : -0.5),
      to.dx,
      to.dy - dy * (to.dy >= from.dy ? 0.5 : -0.5),
      to.dx,
      to.dy,
    );
    return path;
  }

  // ── nodes ──────────────────────────────────────────────────────────
  Color _nodeColor(RgFileNode f) {
    switch (colorBy) {
      case 'folder':
        final hash = f.folderPath.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7FFFFFFF);
        return HSLColor.fromAHSL(1, (hash % 360).toDouble(), 0.55, theme.isDark ? 0.6 : 0.45).toColor();
      case 'depth':
        final order = project.fileOrder[f.path] ?? 1;
        final bucket = ((order - 1) / 3).floor().clamp(0, 8);
        return HSLColor.fromAHSL(
                1, (200 + bucket * 26) % 360.0, 0.65, theme.isDark ? 0.60 : 0.45)
            .toColor();
      case 'connections':
        final c = derived.connections[f.path] ?? 0;
        final t = (c / 8).clamp(0.0, 1.0);
        return Color.lerp(
            const Color(0xFF22C55E), const Color(0xFFEF4444), t)!;
      case 'complexity':
        final level = derived.complexity[f.path]?.level ?? 'Low';
        return switch (level) {
          'Critical' => const Color(0xFFEF4444),
          'High' => const Color(0xFFF59E0B),
          'Medium' => const Color(0xFFEAB308),
          _ => const Color(0xFF22C55E),
        };
      case 'size':
        final t = ((f.size) / 40000).clamp(0.0, 1.0);
        return Color.lerp(const Color(0xFF38BDF8), const Color(0xFFF472B6), t)!;
      case 'type':
      default:
        return Color(RgFileTypes.colorOf(f.extension));
    }
  }

  void _paintNodes(Canvas canvas) {
    for (final entry in positions.entries) {
      final file = derived.fileByPath[entry.key];
      if (file == null) continue;
      final p = entry.value;
      final rect = Rect.fromLTWH(p.x, p.y, rgNodeWidth, rgNodeHeight);
      final selected = selectedNode == file.path;
      final dimmed = selectedNode != null && !connected.contains(file.path);
      final accent = _nodeColor(file);
      final hasIssue = derived.issuesByFile.containsKey(file.path);
      final complexity = derived.complexity[file.path];

      // Card background.
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      final surface = theme.surface.withValues(alpha: dimmed ? 0.35 : 1.0);
      canvas.drawRRect(rrect, Paint()..color = surface);
      if (selected) {
        canvas.drawRRect(
          rrect.inflate(3),
          Paint()
            ..color = theme.accent.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      final borderColor = selected
          ? theme.accent
          : hasIssue
              ? const Color(0xFFEF4444)
              : accent.withValues(alpha: dimmed ? 0.25 : 0.65);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.2 : 1.4,
      );

      final contentAlpha = dimmed ? 0.35 : 1.0;
      // Badge.
      final badgeRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.x + 10, p.y + 11, 34, 34), const Radius.circular(6));
      canvas.drawRRect(
          badgeRect, Paint()..color = accent.withValues(alpha: 0.18 * contentAlpha));
      _text(
        canvas,
        RgFileTypes.badgeOf(file.extension),
        Offset(p.x + 27, p.y + 28),
        color: accent.withValues(alpha: contentAlpha),
        size: 10.5,
        weight: FontWeight.w800,
        maxWidth: 32,
        center: true,
      );

      // Name.
      final nameColor = theme.text.withValues(alpha: contentAlpha);
      _text(canvas, file.name, Offset(p.x + 52, p.y + 13),
          color: nameColor, size: 12.5, weight: FontWeight.w700, maxWidth: 158);

      // Folder/language line.
      _text(
        canvas,
        file.folderPath.isEmpty ? file.language : file.folderPath,
        Offset(p.x + 52, p.y + 30),
        color: theme.muted.withValues(alpha: contentAlpha),
        size: 10,
        maxWidth: 136,
      );

      // Footer stats.
      final imports = derived.imports[file.path] ?? 0;
      final usedBy = derived.usedBy[file.path] ?? 0;
      final stats = <String>[
        _rgFormatSize(file.size),
        if (imports > 0) '↓$imports',
        if (usedBy > 0) '↑$usedBy',
      ].join('  ');
      _text(canvas, stats, Offset(p.x + 10, p.y + 52),
          color: theme.muted.withValues(alpha: contentAlpha), size: 9.5, weight: FontWeight.w600);

      // Markers row (right of footer).
      final markers = <String>[
        if (file.isEntryPoint) '⚡',
        if (derived.orphans.contains(file.path)) '○',
        if (derived.tests.contains(file.path)) '✓',
        if (derived.configs.contains(file.path)) '⚙',
      ];
      if (markers.isNotEmpty) {
        _text(canvas, markers.join(' '), Offset(p.x + 118, p.y + 51),
            color: theme.accent.withValues(alpha: contentAlpha),
            size: 10,
            weight: FontWeight.w700);
      }

      // Complexity badge.
      if (complexity != null) {
        final cColor = switch (complexity.level) {
          'Critical' => const Color(0xFFEF4444),
          'High' => const Color(0xFFF59E0B),
          'Medium' => const Color(0xFFEAB308),
          _ => const Color(0xFF22C55E),
        };
        final cRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(p.x + rgNodeWidth - 26, p.y + 10, 18, 18),
            const Radius.circular(4));
        canvas.drawRRect(
            cRect, Paint()..color = cColor.withValues(alpha: 0.22 * contentAlpha));
        _text(canvas, complexity.level[0], Offset(p.x + rgNodeWidth - 17, p.y + 15),
            color: cColor.withValues(alpha: contentAlpha),
            size: 9.5,
            weight: FontWeight.w800,
            center: true,
            maxWidth: 16);
      }

      // Security indicator.
      if (hasIssue) {
        final issueCount = derived.issuesByFile[file.path]!.length;
        final sRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(p.x + rgNodeWidth - 26, p.y + 32, 18, 18),
            const Radius.circular(9));
        canvas.drawRRect(
            sRect, Paint()..color = const Color(0xFFEF4444).withValues(alpha: 0.9 * contentAlpha));
        _text(canvas, issueCount > 9 ? '!' : '$issueCount',
            Offset(p.x + rgNodeWidth - 17, p.y + 36),
            color: Colors.white.withValues(alpha: contentAlpha),
            size: 8.5,
            weight: FontWeight.w800,
            center: true,
            maxWidth: 16);
      }

      // File order badge.
      final order = project.fileOrder[file.path];
      if (order != null) {
        _text(canvas, '#$order', Offset(p.x + rgNodeWidth - 12, p.y + 54),
            color: theme.muted.withValues(alpha: contentAlpha * 0.8),
            size: 8.5,
            weight: FontWeight.w700,
            maxWidth: 22,
            rightAlign: true);
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset pos, {
    required Color color,
    required double size,
    FontWeight weight = FontWeight.w500,
    double? maxWidth,
    bool center = false,
    bool rightAlign = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: weight,
          fontFamily: 'monospace',
          fontFamilyFallback: const ['Courier New', 'RobotoMono'],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    var dx = pos.dx;
    if (center) dx -= tp.width / 2;
    if (rightAlign) dx -= tp.width;
    tp.paint(canvas, Offset(dx, pos.dy));
  }

  @override
  bool shouldRepaint(covariant _RepoGraphPainter old) => true;
}

TextStyle rgMono({
  double fontSize = 12,
  Color? color,
  FontWeight? fontWeight,
  double? height,
}) =>
    TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Courier New', 'Roboto Mono', 'Menlo'],
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: height,
    );

String _rgFormatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}


// ── Mini-map painter ─────────────────────────────────────────────────────

class _RgMiniMapPainter extends CustomPainter {
  final RgProjectData project;
  final Map<String, RgPoint> positions;
  final double canvasWidth;
  final double canvasHeight;
  final Matrix4 transform;
  final Size viewport;
  final RgTheme theme;

  _RgMiniMapPainter({
    required this.project,
    required this.positions,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.transform,
    required this.viewport,
    required this.theme,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / canvasWidth, size.height / canvasHeight);
    final offX = (size.width - canvasWidth * scale) / 2;
    final offY = (size.height - canvasHeight * scale) / 2;
    Offset map(double x, double y) => Offset(offX + x * scale, offY + y * scale);

    // Nodes as tiny dots coloured by file type.
    for (final entry in positions.entries) {
      final file = project.fileByPath(entry.key);
      if (file == null) continue;
      final p = map(entry.value.x, entry.value.y);
      final w = math.max(2.0, rgNodeWidth * scale);
      final h = math.max(2.0, rgNodeHeight * scale);
      canvas.drawRect(
        Rect.fromLTWH(p.dx, p.dy, w, h),
        Paint()..color = Color(RgFileTypes.colorOf(file.extension)),
      );
    }

    // Current viewport rectangle in graph coordinates.
    try {
      final inverse = Matrix4.inverted(transform);
      final topLeft = MatrixUtils.transformPoint(inverse, Offset.zero);
      final bottomRight = MatrixUtils.transformPoint(
          inverse, Offset(viewport.width, viewport.height));
      var rect = Rect.fromPoints(
        map(topLeft.dx, topLeft.dy),
        map(bottomRight.dx, bottomRight.dy),
      );
      rect = rect.intersect(
          Rect.fromLTWH(offX, offY, canvasWidth * scale, canvasHeight * scale));
      final board = Offset.zero & size;
      final outside = Path.combine(
        PathOperation.difference,
        Path()..addRect(board),
        Path()..addRect(rect),
      );
      canvas.drawPath(
        outside,
        Paint()..color = theme.background.withValues(alpha: 0.55),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = theme.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } catch (_) {}
  }

  @override
  bool shouldRepaint(covariant _RgMiniMapPainter old) => true;
}
