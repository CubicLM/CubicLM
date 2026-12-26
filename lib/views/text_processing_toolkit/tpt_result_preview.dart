part of '../text_processing_toolkit_view.dart';

/// Renders a [TptResult]: preview (image/swatches/gradient/graph), text
/// output, detail line and downloadable artifacts.
class TptResultView extends StatelessWidget {
  final TptResult result;
  final String toolName;
  const TptResultView({super.key, required this.result, required this.toolName});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              result.ok ? LucideIcons.checkCircle2 : LucideIcons.alertCircle,
              size: 16,
              color: result.ok ? Dt.chipSuccess : Colors.red,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                result.detail ?? (result.ok ? 'Done.' : 'Failed.'),
                style: appFont(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: result.ok ? Dt.textSecondary : Colors.red,
                ),
              ),
            ),
          ],
        ),
        if (result.preview != null) ...[
          const SizedBox(height: 12),
          _PreviewBox(preview: result.preview!),
        ],
        if (result.output.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? Dt.cardDark : Dt.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Dt.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('OUTPUT',
                          style: appFont(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Dt.textSecondary)),
                    ),
                    IconButton(
                      tooltip: 'Copy output',
                      icon: const Icon(LucideIcons.copy, size: 16),
                      onPressed: () => tptCopy(context, result.output, 'Output'),
                    ),
                  ],
                ),
                SelectableText(
                  result.output,
                  style: appFont(fontSize: 13, height: 1.35),
                ),
              ],
            ),
          ),
        ],
        if (result.artifacts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('FILES',
              style: appFont(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          const SizedBox(height: 8),
          for (final artifact in result.artifacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${artifact.name} · ${(artifact.bytes.length / 1024).toStringAsFixed(1)} KB',
                      style: appFont(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(LucideIcons.download, size: 15),
                    label: const Text('Save'),
                    onPressed: () async {
                      final saved = await ExportFile.saveBytes(
                        bytes: artifact.bytes,
                        fileName: artifact.name,
                        mimeType: artifact.mime,
                      );
                      if (context.mounted) {
                        context.tptSnack(saved == null
                            ? 'Could not save ${artifact.name}.'
                            : 'Saved ${artifact.name}.');
                      }
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(LucideIcons.share2, size: 15),
                    label: const Text('Share'),
                    onPressed: () async {
                      final ok = await ExportFile.shareBytes(
                        bytes: artifact.bytes,
                        fileName: artifact.name,
                      );
                      if (context.mounted && !ok) {
                        context.tptSnack('Could not share ${artifact.name}.');
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _PreviewBox extends StatelessWidget {
  final TptPreview preview;
  const _PreviewBox({required this.preview});

  @override
  Widget build(BuildContext context) {
    switch (preview.kind) {
      case 'image':
        if (preview.imageBytes != null && preview.imageBytes!.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              preview.imageBytes!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          );
        }
        return const SizedBox.shrink();
      case 'swatches':
        return _Swatches(colors: preview.colors);
      case 'gradient':
        return _GradientBox(colors: preview.colors);
      case 'graph':
        return _GraphBox(data: preview.data);
      default:
        return const SizedBox.shrink();
    }
  }
}

class _Swatches extends StatelessWidget {
  final List<String> colors;
  const _Swatches({required this.colors});

  @override
  Widget build(BuildContext context) {
    if (colors.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final hex in colors)
          GestureDetector(
            onTap: () => tptCopy(context, hex, 'Colour $hex'),
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: _parseHexColor(hex),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Dt.hairline),
              ),
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                color: Colors.black.withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  hex,
                  style: appFont(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _GradientBox extends StatelessWidget {
  final List<String> colors;
  const _GradientBox({required this.colors});

  @override
  Widget build(BuildContext context) {
    if (colors.length < 2) return const SizedBox.shrink();
    return Container(
      height: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Dt.hairline),
        gradient: LinearGradient(
          colors: colors.map(_parseHexColor).toList(),
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
    );
  }
}

class _GraphBox extends StatelessWidget {
  final Map<String, dynamic> data;
  const _GraphBox({required this.data});

  @override
  Widget build(BuildContext context) {
    final seriesRaw = data['series'];
    final series = <List<List<double>>>[];
    if (seriesRaw is List) {
      for (final s in seriesRaw) {
        if (s is List) {
          final pts = <List<double>>[];
          for (final p in s) {
            if (p is List && p.length >= 2) {
              pts.add([(p[0] as num).toDouble(), (p[1] as num).toDouble()]);
            }
          }
          series.add(pts);
        }
      }
    }
    final xMin = (data['xMin'] as num?)?.toDouble() ?? -10;
    final xMax = (data['xMax'] as num?)?.toDouble() ?? 10;
    final yMin = (data['yMin'] as num?)?.toDouble() ?? -10;
    final yMax = (data['yMax'] as num?)?.toDouble() ?? 10;
    final rootsRaw = data['roots'];
    final roots = <double>[
      if (rootsRaw is List)
        for (final r in rootsRaw)
          if (r is num) r.toDouble(),
    ];
    return Container(
      height: 260,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Dt.hairline),
        color: Theme.of(context).brightness == Brightness.dark
            ? Dt.cardDark
            : Colors.white,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          painter: _GraphPainter(
            series: series,
            xMin: xMin,
            xMax: xMax,
            yMin: yMin,
            yMax: yMax,
            showGrid: data['showGrid'] != false,
            showAxes: data['showAxes'] != false,
            showNumbers: data['showNumbers'] != false,
            roots: roots,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  final List<List<List<double>>> series;
  final double xMin, xMax, yMin, yMax;
  final bool showGrid, showAxes, showNumbers, dark;
  final List<double> roots;

  _GraphPainter({
    required this.series,
    required this.xMin,
    required this.xMax,
    required this.yMin,
    required this.yMax,
    required this.showGrid,
    required this.showAxes,
    required this.showNumbers,
    required this.roots,
    required this.dark,
  });

  static const _lineColors = [
    Color(0xFFD97757),
    Color(0xFF2563EB),
    Color(0xFF059669),
    Color(0xFF9333EA),
    Color(0xFFDC2626),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pad = showNumbers ? 28.0 : 8.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    if (w <= 0 || h <= 0) return;
    Offset map(double x, double y) => Offset(
          pad + (x - xMin) / (xMax - xMin) * w,
          pad + h - (y - yMin) / (yMax - yMin) * h,
        );
    final gridPaint = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.08)
      ..strokeWidth = 1;
    final axisPaint = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    final labelStyle = TextStyle(
      color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.6),
      fontSize: 9,
    );

    void drawLabel(String text, Offset offset) {
      if (!showNumbers) return;
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, offset);
    }

    if (showGrid) {
      final xStep = _niceStep((xMax - xMin) / 10);
      final yStep = _niceStep((yMax - yMin) / 10);
      for (var gx = _ceilToStep(xMin, xStep); gx <= xMax; gx += xStep) {
        final a = map(gx, yMin);
        final b = map(gx, yMax);
        canvas.drawLine(a, b, gridPaint);
        drawLabel(_trim(gx), Offset(a.dx - 10, size.height - pad + 3));
      }
      for (var gy = _ceilToStep(yMin, yStep); gy <= yMax; gy += yStep) {
        final a = map(xMin, gy);
        final b = map(xMax, gy);
        canvas.drawLine(a, b, gridPaint);
        drawLabel(_trim(gy), Offset(2, a.dy - 4));
      }
    }
    if (showAxes) {
      if (xMin < 0 && xMax > 0) {
        canvas.drawLine(map(0, yMin), map(0, yMax), axisPaint);
      }
      if (yMin < 0 && yMax > 0) {
        canvas.drawLine(map(xMin, 0), map(xMax, 0), axisPaint);
      }
    }
    for (var s = 0; s < series.length; s++) {
      final paint = Paint()
        ..color = _lineColors[s % _lineColors.length]
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final path = Path();
      var started = false;
      for (final pt in series[s]) {
        final x = pt[0], y = pt[1];
        if (y < yMin || y > yMax) {
          started = false;
          continue;
        }
        final offset = map(x, y);
        if (!started) {
          path.moveTo(offset.dx, offset.dy);
          started = true;
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      canvas.drawPath(path, paint);
    }
    final rootPaint = Paint()..color = Colors.red;
    for (final r in roots) {
      if (r < xMin || r > xMax) continue;
      final center = map(r, 0);
      canvas.drawCircle(center, 4, rootPaint);
    }
  }

  double _niceStep(double raw) {
    if (raw <= 0) return 1;
    final pow10 = mathPow10(raw);
    final candidates = [1.0, 2.0, 2.5, 5.0, 10.0];
    for (final c in candidates) {
      if (c * pow10 >= raw) return c * pow10;
    }
    return 10 * pow10;
  }

  double mathPow10(double v) {
    var e = 0;
    var x = v;
    while (x >= 10) {
      x /= 10;
      e++;
    }
    while (x < 1) {
      x *= 10;
      e--;
    }
    double result = 1;
    for (var i = 0; i < e.abs(); i++) {
      result *= e >= 0 ? 10 : 0.1;
    }
    return result;
  }

  double _ceilToStep(double v, double step) {
    final q = v / step;
    return (q.ceilToDouble()) * step;
  }

  String _trim(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.series != series || old.xMax != xMax || old.yMax != yMax;
}
