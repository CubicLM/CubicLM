part of 'best_output_pipeline.dart';

class _CouncilNode extends StatelessWidget {
  final CouncilParticipant participant;
  final String scoreLabel;
  final bool isWinner;
  final VoidCallback onTap;

  const _CouncilNode({
    required this.participant,
    required this.onTap,
    this.scoreLabel = '',
    this.isWinner = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${participant.name}\n${participant.pick.model}',
      waitDuration: const Duration(milliseconds: 450),
      child: Obx(
        () => Semantics(
          button: true,
          label:
              '${participant.name}, ${boStatusLabel(participant.status.value)}'
              '${participant.usedHelper.value ? ', using backup model' : ''}'
              '. Tap for details.',
          child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Obx(() {
            final p = participant;
            final st = p.status.value;
            final active = p.isBusy;
            final err = st == 'error';
            final color = p.color;
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final hint = Theme.of(context).hintColor;
            final badgeColor = err
                ? AppColors.error
                : active
                    ? color
                    : st == 'ready'
                        ? AppColors.success
                        : hint.withValues(alpha: 0.55);
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .cardColor
                    .withValues(alpha: isDark ? 0.95 : 0.97),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: err
                      ? AppColors.error.withValues(alpha: 0.55)
                      : isWinner
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.85)
                          : active
                              ? color.withValues(alpha: 0.65)
                              : Colors.transparent,
                  width: isWinner ? 1.6 : 1.2,
                ),
                boxShadow: active || isWinner
                    ? [
                        BoxShadow(
                          color: (isWinner ? const Color(0xFFF59E0B) : color)
                              .withValues(alpha: 0.24),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(color, Colors.white, 0.2)!,
                              color,
                            ],
                          ),
                        ),
                        child: Text(
                          boInitial(p.name),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(context).cardColor,
                            border: Border.all(
                              color: badgeColor,
                              width: 1.2,
                            ),
                          ),
                          child: Icon(
                            boStatusIcon(st),
                            size: 9.5,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      if (p.usedHelper.value)
                        Positioned(
                          left: -4,
                          top: -4,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.warning,
                            ),
                            child: const Icon(
                              LucideIcons.shieldCheck,
                              size: 9,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      if (isWinner)
                        Positioned(
                          right: -6,
                          top: -6,
                          child: Container(
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFF59E0B),
                              border: Border.all(
                                color: Theme.of(context).cardColor,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.crown,
                              size: 9.5,
                              color: Colors.white,
                            ),
                          ),
                        )
                      else if (scoreLabel.isNotEmpty)
                        Positioned(
                          right: -12,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: color.withValues(alpha: 0.45),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              scoreLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 7.5,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 8.8,
                      fontWeight: FontWeight.w700,
                      height: 1.08,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    boStatusLabel(st).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 7,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: err
                          ? AppColors.error
                          : active
                              ? color
                              : hint,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
          ),
        ),
      ),
    );
  }
}

class _CenterBadge extends StatelessWidget {
  final BestOutputController c;
  const _CenterBadge({required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final phase = c.phase.value;
      final info = _phaseVisual(phase);
      final active = c.participants
          .where((p) => p.status.value == 'ready')
          .length;
      final total = c.participants.length;
      final running = c.running.value;
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).cardColor,
          border: Border.all(
            color: info.color.withValues(alpha: 0.55),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: info.color.withValues(alpha: running ? 0.28 : 0.1),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(info.icon, size: 19, color: info.color),
            const SizedBox(height: 2),
            Text(
              info.label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: info.color,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '$active/$total ready',
              maxLines: 1,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 7.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
        ),
      );
    });
  }
}

({IconData icon, Color color, String label}) _phaseVisual(String phase) {
  switch (phase) {
    case 'answers':
      return (
        icon: LucideIcons.pencil,
        color: const Color(0xFF8B5CF6),
        label: 'ANSWERS',
      );
    case 'review':
      return (
        icon: LucideIcons.eye,
        color: const Color(0xFF38BDF8),
        label: 'PEER REVIEW',
      );
    case 'discussion':
      return (
        icon: LucideIcons.messagesSquare,
        color: const Color(0xFFEC4899),
        label: 'DEBATE',
      );
    case 'vote':
      return (
        icon: LucideIcons.vote,
        color: const Color(0xFF10B981),
        label: 'VOTE',
      );
    case 'finalizing':
      return (
        icon: LucideIcons.sparkles,
        color: Dt.accent,
        label: 'FINAL',
      );
    case 'done':
      return (
        icon: LucideIcons.checkCircle2,
        color: AppColors.success,
        label: 'DONE',
      );
    case 'stopped':
      return (
        icon: LucideIcons.square,
        color: AppColors.warning,
        label: 'STOPPED',
      );
    default:
      return (
        icon: LucideIcons.circleDashed,
        color: const Color(0xFF8A7E72),
        label: 'READY',
      );
  }
}

List<Offset> _nodeCenters(Size size, int n) {
  final w = size.width;
  final h = size.height;
  if (n <= 0) return const [];
  if (n == 1) return [Offset(w / 2, h / 2 - 44)];
  if (n == 2) {
    return [
      Offset(w * 0.21, h / 2),
      Offset(w * 0.79, h / 2),
    ];
  }
  final r = math.min(w, h) * 0.33;
  final out = <Offset>[];
  for (var i = 0; i < n; i++) {
    final angle = -math.pi / 2 + 2 * math.pi * i / n;
    out.add(Offset(
      w / 2 + r * math.cos(angle),
      h / 2 + r * math.sin(angle),
    ));
  }
  var minY = out.first.dy;
  var maxY = out.first.dy;
  for (final p in out) {
    if (p.dy < minY) minY = p.dy;
    if (p.dy > maxY) maxY = p.dy;
  }
  final shift = h / 2 - (minY + maxY) / 2;
  if (shift.abs() > 0.5) {
    for (var i = 0; i < out.length; i++) {
      out[i] = Offset(out[i].dx, out[i].dy + shift);
    }
  }
  return out;
}

class _LiveExchangeSpotlight extends StatelessWidget {
  final BestOutputController c;
  const _LiveExchangeSpotlight({required this.c});

  CouncilParticipant? _find(String id) {
    for (final p in c.participants) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final flows = c.flows.toList();
      final events = c.events;
      // Prefer the latest direct model-to-model event if available, or active flow.
      CouncilEvent? directEvent;
      for (final e in events) {
        if (e.fromId.isNotEmpty && e.toId.isNotEmpty) {
          directEvent = e;
          break;
        }
      }

      String fromId = '';
      String toId = '';
      String kind = '';
      String snippet = '';
      String badge = '';

      if (flows.isNotEmpty) {
        final f = flows.first;
        fromId = f.fromId;
        toId = f.toId;
        kind = f.kind;
        switch (kind) {
          case 'reading':
            badge = 'SHARING';
            break;
          case 'critique':
            badge = 'FIGHT / CRITIQUE';
            break;
          case 'reply':
            badge = 'DEFENDING';
            break;
          case 'vote':
            badge = 'VOTING';
            break;
          case 'synthesis':
            badge = 'MERGING';
            break;
        }
      }

      if (directEvent != null &&
          (flows.isEmpty ||
              directEvent.kind == 'rating' ||
              directEvent.kind == 'vote')) {
        fromId = directEvent.fromId;
        toId = directEvent.toId;
        kind = directEvent.kind;
        snippet = directEvent.text;
        if (badge.isEmpty) {
          badge = kind == 'vote'
              ? 'FINAL VOTE'
              : kind == 'rating'
                  ? 'PEER MARK'
                  : 'EXCHANGE';
        }
      } else if (flows.isNotEmpty && events.isNotEmpty) {
        snippet = events.first.text;
      }

      final from = _find(fromId);
      final to = _find(toId);
      if (from == null || to == null) return const SizedBox.shrink();

      final color = boKindColor(kind);
      final hint = Theme.of(context).hintColor;

      return AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _miniAvatar(from),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    from.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: from.color,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(boKindIcon(kind), size: 10, color: color),
                        const SizedBox(width: 4),
                        Text(
                          badge,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(LucideIcons.arrowRight, size: 10, color: color),
                      ],
                    ),
                  ),
                ),
                _miniAvatar(to),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    to.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: to.color,
                    ),
                  ),
                ),
              ],
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                snippet,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  height: 1.35,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.85),
                ),
              ),
            ] else ...[
              const SizedBox(height: 3),
              Text(
                'Live council exchange in progress…',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: hint,
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _miniAvatar(CouncilParticipant p) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.color,
      ),
      child: Text(
        boInitial(p.name),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _FlowLegend extends StatelessWidget {
  const _FlowLegend();

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    Widget item(String label, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: hint,
              ),
            ),
          ],
        );
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        item('Reading / critique', const Color(0xFF38BDF8)),
        item('Replying', const Color(0xFFEC4899)),
        item('Voting', const Color(0xFF10B981)),
        item('Merging', Dt.accent),
      ],
    );
  }
}

class _CouncilPainter extends CustomPainter {
  final double progress;
  final Map<String, Offset> centers;
  final Map<String, Color> colors;
  final List<CouncilFlow> flows;
  final Map<String, String> statuses;
  final String winnerId;
  final bool isDark;

  _CouncilPainter({
    required this.progress,
    required this.centers,
    required this.colors,
    required this.flows,
    required this.statuses,
    required this.isDark,
    this.winnerId = '',
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ids = centers.keys.toList();
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = (isDark ? Colors.white : Colors.black)
          .withValues(alpha: isDark ? 0.08 : 0.07);
    for (var i = 0; i < ids.length; i++) {
      for (var j = i + 1; j < ids.length; j++) {
        canvas.drawLine(centers[ids[i]]!, centers[ids[j]]!, base);
      }
    }

    // Pulses around active model nodes + red ring around errored ones.
    final pulse = 0.5 + 0.5 * math.sin(progress * math.pi * 2);
    for (final id in ids) {
      final st = statuses[id] ?? '';
      final center = centers[id]!;
      final color = colors[id] ?? Dt.accent;
      final busy = st == 'writing' ||
          st == 'reading' ||
          st == 'thinking' ||
          st == 'voting';
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: 88 + pulse * 4,
          height: 84 + pulse * 4,
        ),
        const Radius.circular(22),
      );
      if (st == 'error') {
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = AppColors.error.withValues(alpha: 0.55),
        );
      } else if (winnerId.isNotEmpty && id == winnerId) {
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..color = const Color(0xFFF59E0B).withValues(alpha: 0.72),
        );
      } else if (busy) {
        canvas.drawRRect(
          rect,
          Paint()..color = color.withValues(alpha: 0.05 + 0.08 * pulse),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = color.withValues(alpha: 0.32 + 0.35 * pulse),
        );
      }
    }

    // Animated communication flows.
    for (final flow in flows) {
      final from = centers[flow.fromId];
      final to = centers[flow.toId];
      if (from == null || to == null) continue;
      final dir = to - from;
      final dist = dir.distance;
      if (dist < 1) continue;
      final fromColor = colors[flow.fromId] ?? Dt.accent;
      final toColor = colors[flow.toId] ?? Dt.accent;
      final kindColor = boKindColor(flow.kind);
      final normal = Offset(-dir.dy / dist, dir.dx / dist);
      final mid =
          Offset((from.dx + to.dx) / 2, (from.dy + to.dy) / 2);
      final curve = (dist * 0.18).clamp(10.0, 34.0);
      final ctrl = mid + normal * curve;
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, to.dx, to.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = kindColor.withValues(alpha: 0.28),
      );
      final dashed = _dashedPath(path, progress);
      final shader = ui.Gradient.linear(
        from,
        to,
        [fromColor, kindColor, toColor],
        const [0.0, 0.55, 1.0],
      );
      canvas.drawPath(
        dashed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = kindColor.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        dashed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = shader,
      );
      // Multi-particle traveling trail + directional arrowhead pointing to target.
      for (final metric in path.computeMetrics()) {
        final total = metric.length;
        if (total <= 0) continue;

        // Directional arrowhead at ~58% along curve (visible between node cards).
        // Note: Tangent.angle is -atan2(dy, dx), so compute angle from vector!
        final arrowTangent = metric.getTangentForOffset(0.58 * total);
        if (arrowTangent != null) {
          final pos = arrowTangent.position;
          final angle =
              math.atan2(arrowTangent.vector.dy, arrowTangent.vector.dx);
          final arrowPath = Path();
          const arrowSize = 8.5;
          arrowPath.moveTo(
            pos.dx + arrowSize * 0.45 * math.cos(angle),
            pos.dy + arrowSize * 0.45 * math.sin(angle),
          );
          arrowPath.lineTo(
            pos.dx - arrowSize * math.cos(angle - math.pi / 5.2),
            pos.dy - arrowSize * math.sin(angle - math.pi / 5.2),
          );
          arrowPath.lineTo(
            pos.dx - arrowSize * math.cos(angle + math.pi / 5.2),
            pos.dy - arrowSize * math.sin(angle + math.pi / 5.2),
          );
          arrowPath.close();
          canvas.drawPath(
            arrowPath,
            Paint()
              ..color = kindColor.withValues(alpha: 0.45)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
          );
          canvas.drawPath(arrowPath, Paint()..color = kindColor);
        }

        // Debate / fight clash spark at the curve midpoint.
        if (flow.kind == 'critique' || flow.kind == 'reply') {
          final midTangent = metric.getTangentForOffset(0.50 * total);
          if (midTangent != null) {
            final mPos = midTangent.position;
            final sparkR = 5.5 + pulse * 3.5;
            canvas.drawCircle(
              mPos,
              sparkR + 3,
              Paint()
                ..color = kindColor.withValues(alpha: 0.16 + 0.14 * pulse)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
            );
            canvas.drawCircle(
              mPos,
              sparkR,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4
                ..color = kindColor.withValues(alpha: 0.55 + 0.35 * pulse),
            );
          }
        }

        // 3 traveling pulse dots with staggered trail offsets
        for (var pIdx = 0; pIdx < 3; pIdx++) {
          final offsetFrac = ((progress + pIdx * 0.32) % 1.0);
          final tangent = metric.getTangentForOffset(offsetFrac * total);
          if (tangent == null) continue;
          final pos = tangent.position;
          final alphaMul = (1.0 - (pIdx * 0.28)).clamp(0.2, 1.0);
          canvas.drawCircle(
            pos,
            7.5 * alphaMul,
            Paint()
              ..color = kindColor.withValues(alpha: 0.30 * alphaMul)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
          canvas.drawCircle(
            pos,
            3.8 * alphaMul,
            Paint()..color = Color.lerp(kindColor, Colors.white, 0.55)!,
          );
          canvas.drawCircle(
            pos,
            1.8 * alphaMul,
            Paint()..color = Colors.white.withValues(alpha: 0.9),
          );
        }
      }
    }
  }

  Path _dashedPath(Path source, double progress) {
    final out = Path();
    const dash = 7.0;
    const gap = 9.0;
    const period = dash + gap;
    for (final metric in source.computeMetrics()) {
      final len = metric.length;
      if (len <= 0) continue;
      var start = (progress * period) % period - period;
      while (start < len) {
        final s = math.max(0.0, start);
        final e = math.min(len, start + dash);
        if (e > s) out.addPath(metric.extractPath(s, e), Offset.zero);
        start += period;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant _CouncilPainter old) {
    return old.progress != progress ||
        old.isDark != isDark ||
        old.flows != flows ||
        old.statuses != statuses ||
        old.centers != centers ||
        old.colors != colors ||
        old.winnerId != winnerId;
  }
}

