import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/best_output_engine.dart';
import '../../widgets/app_ui.dart';
import 'best_output_shared.dart';

part 'best_output_chrome.dart';
part 'best_output_council.dart';
part 'best_output_feed.dart';

/// Live visual council: animated wire between models, round progress,
/// flow legend and the debate activity feed.
class BestOutputPipelineCard extends StatelessWidget {
  final BestOutputController c;
  const BestOutputPipelineCard({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (c.participants.isEmpty) return const SizedBox.shrink();
      final running = c.running.value;
      final phase = c.phase.value;
      final duration = c.runDurationLabel;
      return boCard(
        context,
        children: [
          boHeader(
            context,
            icon: LucideIcons.network,
            title: 'Live council pipeline',
            subtitle: duration.isEmpty
                ? 'Moving colored flows show who is reading, replying to, or voting on whose output.'
                : 'Last run: $duration · Moving colored flows show who read, replied to, or voted on whose output.',
            trailing: running
                ? const _StatusBadge(
                    label: 'LIVE',
                    color: AppColors.error,
                    icon: LucideIcons.radio,
                  )
                : phase == 'done'
                    ? const _StatusBadge(
                        label: 'DONE',
                        color: AppColors.success,
                        icon: LucideIcons.checkCircle2,
                      )
                    : phase == 'stopped'
                        ? const _StatusBadge(
                            label: 'STOPPED',
                            color: AppColors.warning,
                            icon: LucideIcons.square,
                          )
                        : null,
          ),
          const SizedBox(height: 10),
          _PhaseStrip(c: c),
          const SizedBox(height: 8),
          _LiveCommunicationHeader(c: c),
          const SizedBox(height: 2),
          BestOutputPipelineCanvas(c: c),
          const SizedBox(height: 8),
          _LiveExchangeSpotlight(c: c),
          const SizedBox(height: 8),
          const _FlowLegend(),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 8),
          _ActivityFeed(c: c),
        ],
      );
    });
  }
}

class BestOutputPipelineCanvas extends StatefulWidget {
  final BestOutputController c;
  const BestOutputPipelineCanvas({super.key, required this.c});

  @override
  State<BestOutputPipelineCanvas> createState() =>
      _BestOutputPipelineCanvasState();
}

class _BestOutputPipelineCanvasState extends State<BestOutputPipelineCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Obx(() {
      final c = widget.c;
      final parts = c.participants.toList();
      if (parts.isEmpty) return const SizedBox.shrink();
      final flows = c.flows.toList();
      final winnerId = c.winnerId.value;
      final statuses = {
        for (final p in parts) p.id: p.status.value,
      };
      final colors = {
        for (final p in parts) p.id: p.color,
      };
      // Live score badge per participant: final vote % if available,
      // otherwise live peer-review average out of 10.
      final scoreLabels = <String, String>{};
      if (c.votes.isNotEmpty) {
        for (final t in c.votes) {
          if (t.percent > 0) {
            scoreLabels[t.id] = '${t.percent.toStringAsFixed(0)}%';
          }
        }
      } else if (c.ratings.isNotEmpty) {
        final byTarget = <String, List<double>>{};
        for (final r in c.ratings) {
          byTarget.putIfAbsent(r.targetId, () => []).add(r.score);
        }
        for (final entry in byTarget.entries) {
          final avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
          scoreLabels[entry.key] = avg.toStringAsFixed(1);
        }
      }
      // Pause the ambient animation when the council is idle (battery) and
      // always honor the system reduced-motion setting.
      final reducedMotion = MediaQuery.of(context).disableAnimations;
      if (!reducedMotion && c.running.value && !_anim.isAnimating) {
        _anim.repeat();
      } else if ((reducedMotion || !c.running.value) &&
          _anim.isAnimating) {
        _anim.stop();
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(builder: (context, constraints) {
              final size = constraints.biggest;
              final centersList = _nodeCenters(size, parts.length);
              final centers = {
                for (var i = 0; i < parts.length; i++)
                  parts[i].id: centersList[i],
              };
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _anim,
                      builder: (_, __) => CustomPaint(
                        painter: _CouncilPainter(
                          progress: _anim.value,
                          centers: centers,
                          colors: colors,
                          flows: flows,
                          statuses: statuses,
                          winnerId: winnerId,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < parts.length; i++) ...[
                    Positioned(
                      left: centersList[i].dx - 55,
                      top: centersList[i].dy - 64,
                      width: 110,
                      child: Center(
                        child: _ThoughtBubble(participant: parts[i]),
                      ),
                    ),
                    Positioned(
                      left: centersList[i].dx - 40,
                      top: centersList[i].dy - 38,
                      width: 80,
                      height: 76,
                      child: _CouncilNode(
                        participant: parts[i],
                        scoreLabel: scoreLabels[parts[i].id] ?? '',
                        isWinner: winnerId.isNotEmpty &&
                            winnerId == parts[i].id,
                        onTap: () => _showParticipantSheet(
                            context, widget.c, parts[i]),
                      ),
                    ),
                  ],
                  Positioned(
                    left: size.width / 2 - 38,
                    top: size.height / 2 - 38,
                    width: 76,
                    height: 76,
                    child: _CenterBadge(c: widget.c),
                  ),
                ],
              );
            }),
          ),
        ),
      );
    });
  }
}

