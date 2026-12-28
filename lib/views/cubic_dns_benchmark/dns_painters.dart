part of '../cubic_dns_benchmark_view.dart';

// ── Bar chart ────────────────────────────────────────────────────────────

class _DnsBarChart extends StatelessWidget {
  final List<({String label, double value, Color color})> entries;
  final double maxValue;
  final String unit;

  const _DnsBarChart({
    required this.entries,
    required this.maxValue,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Dt.hairline),
      ),
      child: Column(
        children: [
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(e.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: appFont(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Dt.textSecondary)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: maxValue == 0 ? 0 : e.value / maxValue,
                        minHeight: 12,
                        backgroundColor: Dt.hairline,
                        color: e.color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 56,
                    child: Text(
                      '${e.value.toStringAsFixed(e.value < 10 ? 1 : 0)}$unit',
                      style: appFont(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── World-map painter (equirectangular dots, aggregated by rounded cell) ─

class _DnsWorldPainter extends CustomPainter {
  final List<DnsProvider> providers;
  final Map<String, DnsTestResult> results;
  final bool dark;

  _DnsWorldPainter({
    required this.providers,
    required this.results,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF0A0A0A) : const Color(0xFFF9F9F9),
    );
    // Graticule.
    final grid = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var i = 1; i < 6; i++) {
      final x = size.width * i / 6;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    Offset project(double lat, double lng) => Offset(
          (lng + 180) / 360 * size.width,
          (90 - lat) / 180 * size.height,
        );

    // Aggregate providers into ~4° cells so dense clusters render as one
    // growing dot (like the reference map's clustered markers).
    final cells = <String, List<DnsProvider>>{};
    for (final p in providers) {
      final key = '${(p.lat / 4).round()}:${(p.lng / 4).round()}';
      (cells[key] ??= []).add(p);
    }
    for (final group in cells.values) {
      final lat =
          group.fold<double>(0, (a, p) => a + p.lat) / group.length;
      final lng =
          group.fold<double>(0, (a, p) => a + p.lng) / group.length;
      final tested = group
          .map((p) => results[p.id])
          .where((r) => r != null && r.status == DnsResultStatus.complete)
          .toList();
      Color color;
      if (tested.isEmpty) {
        color = const Color(0xFF9CA3AF);
      } else {
        final best =
            tested.map((r) => r!.avgLatency).reduce(math.min);
        color = switch (dnsSpeedCategory(best)) {
          DnsSpeedCategory.fast => const Color(0xFF10B981),
          DnsSpeedCategory.medium => const Color(0xFFF59E0B),
          DnsSpeedCategory.slow => const Color(0xFFF43F5E),
          DnsSpeedCategory.unknown => const Color(0xFF9CA3AF),
        };
      }
      final radius = (4.0 + group.length * 1.4).clamp(3.0, 14.0);
      final center = project(lat, lng);
      canvas.drawCircle(center, radius + 3,
          Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawCircle(center, radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _DnsWorldPainter old) => true;
}
