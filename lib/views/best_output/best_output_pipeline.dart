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

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseStrip extends StatelessWidget {
  final BestOutputController c;
  const _PhaseStrip({required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final debating = c.useDiscussion.value;
      final steps = <(String, String)>[
        ('answers', 'Answers'),
        ('review', 'Peer review'),
        if (debating) ('discussion', 'Debate'),
        ('vote', 'Vote'),
        ('finalizing', 'Final'),
      ];
      final phase = c.phase.value;
      final running = c.running.value;
      var current = steps.indexWhere((s) => s.$1 == phase);
      if (phase == 'done') current = steps.length;
      if (phase == 'stopped') current = -1;
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < steps.length; i++)
            Builder(builder: (context) {
              final done =
                  phase == 'done' || (current >= 0 && i < current);
              final active = running && i == current;
              final color = done
                  ? AppColors.success
                  : active
                      ? Dt.accent
                      : Theme.of(context).hintColor;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: done
                      ? AppColors.success.withValues(alpha: 0.1)
                      : active
                          ? Dt.accent.withValues(alpha: 0.12)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: done
                        ? AppColors.success.withValues(alpha: 0.35)
                        : active
                            ? Dt.accent.withValues(alpha: 0.45)
                            : Theme.of(context)
                                .dividerColor
                                .withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      done
                          ? LucideIcons.checkCircle2
                          : active
                              ? LucideIcons.circleDot
                              : LucideIcons.circle,
                      size: 11,
                      color: color,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${i + 1}. ${steps[i].$2}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: done || active
                            ? color
                            : Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      );
    });
  }
}

class _LiveCommunicationHeader extends StatelessWidget {
  final BestOutputController c;
  const _LiveCommunicationHeader({required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final running = c.running.value;
      final phase = c.phase.value;
      final flows = c.flows.toList();

      if (!running && phase != 'done' && phase != 'stopped') {
        return const SizedBox.shrink();
      }

      String message = '';
      IconData icon = LucideIcons.radio;
      Color color = Dt.accent;

      if (flows.isNotEmpty) {
        final f = flows.first;
        final fromPart = c.participants.firstWhereOrNull((p) => p.id == f.fromId);
        final toPart = c.participants.firstWhereOrNull((p) => p.id == f.toId);
        final fromName = fromPart?.name ?? f.fromId;
        final toName = toPart?.name ?? f.toId;
        color = boKindColor(f.kind);
        icon = boKindIcon(f.kind);
        switch (f.kind) {
          case 'reading':
            message = '$fromName ➔ Reading $toName\'s output';
            break;
          case 'critique':
            message = '$fromName ⚔️ Critiquing $toName\'s reasoning & knowledge';
            break;
          case 'reply':
            message = '$fromName 🛡️ Defending answer & replying to $toName';
            break;
          case 'vote':
            message = '$fromName 🗳️ Scoring $toName for final peer vote';
            break;
          case 'synthesis':
            message = '$toName ✨ Merging strongest points from $fromName';
            break;
          default:
            message = '$fromName ➔ $toName';
        }
      } else if (running) {
        final activePart = c.participants.firstWhereOrNull((p) => p.isBusy);
        if (activePart != null) {
          color = activePart.color;
          final st = activePart.status.value;
          if (st == 'writing') {
            icon = LucideIcons.pencil;
            message = '${activePart.name} ✍️ Writing independent answer...';
          } else if (st == 'thinking') {
            icon = LucideIcons.brain;
            message = '${activePart.name} 🧠 Thinking & synthesizing consensus...';
          } else {
            icon = LucideIcons.sparkles;
            message = '${activePart.name} is working (${boStatusLabel(st)})...';
          }
        } else {
          message = 'Council active · ${c.stepLabel.value}';
        }
      } else if (phase == 'done') {
        icon = LucideIcons.trophy;
        color = AppColors.success;
        final winner = c.participants.firstWhereOrNull((p) => p.id == c.winnerId.value);
        if (winner != null) {
          message = '🏆 Final Consensus Reached! Top Voted: ${winner.name}';
        } else {
          message = 'Council finished successfully';
        }
      } else if (phase == 'stopped') {
        icon = LucideIcons.square;
        color = AppColors.warning;
        message = 'Council execution stopped';
      }

      if (message.isEmpty) return const SizedBox.shrink();

      return AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ThoughtBubble extends StatelessWidget {
  final CouncilParticipant participant;
  const _ThoughtBubble({required this.participant});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final p = participant;
      final st = p.status.value;
      if (st == 'idle') return const SizedBox.shrink();

      String label = '';
      IconData icon = LucideIcons.circle;
      Color color = p.color;

      if (st == 'writing') {
        icon = LucideIcons.pencil;
        label = 'Writing...';
      } else if (st == 'reading') {
        icon = LucideIcons.eye;
        label = 'Reading...';
        color = const Color(0xFF38BDF8);
      } else if (st == 'thinking') {
        icon = LucideIcons.brain;
        label = 'Thinking...';
        color = const Color(0xFF8B5CF6);
      } else if (st == 'voting') {
        icon = LucideIcons.vote;
        label = 'Scoring...';
        color = const Color(0xFF10B981);
      } else if (st == 'error') {
        icon = LucideIcons.alertCircle;
        label = p.usedHelper.value ? 'Backup Active' : 'Error';
        color = AppColors.error;
      } else if (st == 'ready') {
        if (p.usedHelper.value) {
          icon = LucideIcons.shieldCheck;
          label = 'Backup Active';
          color = AppColors.warning;
        } else if (p.revised.value) {
          icon = LucideIcons.sparkles;
          label = 'Revised!';
          color = Dt.accent;
        } else {
          return const SizedBox.shrink();
        }
      }

      if (label.isEmpty) return const SizedBox.shrink();

      return AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: color.withValues(alpha: 0.6), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.25),
              blurRadius: 6,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 9, color: color),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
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

class _ActivityFeed extends StatelessWidget {
  final BestOutputController c;
  const _ActivityFeed({required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (c.events.isEmpty) {
        return Text(
          'Debate activity will appear here as the council runs.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            color: Theme.of(context).hintColor,
          ),
        );
      }
      final shown = c.events.take(6).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'DEBATE ACTIVITY',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const Spacer(),
              if (c.events.length > shown.length)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 26),
                  ),
                  onPressed: () => _showEventLog(context, c),
                  child: Text(
                    'Full log (${c.events.length})',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          for (final e in shown) _eventRow(context, e),
        ],
      );
    });
  }

  Widget _eventRow(BuildContext context, CouncilEvent e) {
    final color = boKindColor(e.kind);
    final emphasize = e.kind == 'helper' || e.kind == 'error';
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: emphasize
          ? BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(boKindIcon(e.kind), size: 11, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              e.text,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.8,
                height: 1.35,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: e.kind == 'error'
                    ? AppColors.error
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.88),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _showEventLog(BuildContext context, BestOutputController c) {
  showAppBottomSheet<void>(
    context,
    builder: (ctx) {
      final screenH = MediaQuery.sizeOf(ctx).height;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenH * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 6),
              child: Row(
                children: [
                  const Icon(LucideIcons.history,
                      size: 19, color: Dt.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Full debate log',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Obx(() {
                final events = c.events.toList();
                if (events.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No activity yet.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: Theme.of(ctx).hintColor,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: events.length,
                  itemBuilder: (_, i) {
                    final e = events[i];
                    final color = boKindColor(e.kind);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child:
                                Icon(boKindIcon(e.kind), size: 12, color: color),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              e.text,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.2,
                                height: 1.4,
                                color: e.kind == 'error'
                                    ? AppColors.error
                                    : Theme.of(ctx)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.88),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      );
    },
  );
}

void _showParticipantSheet(
  BuildContext context,
  BestOutputController c,
  CouncilParticipant part,
) {
  showAppBottomSheet<void>(
    context,
    builder: (ctx) => _ParticipantSheet(c: c, part: part),
  );
}

class _ParticipantSheet extends StatelessWidget {
  final BestOutputController c;
  final CouncilParticipant part;

  const _ParticipantSheet({required this.c, required this.part});

  String _nameOf(String id) {
    for (final p in c.participants) {
      if (p.id == id) return p.name;
    }
    return id;
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screenH * 0.82),
      child: Obx(() {
        final hint = Theme.of(context).hintColor;
        final answer = part.finalAnswer.value.trim().isNotEmpty
            ? part.finalAnswer.value.trim()
            : part.answer.value.trim();
        final original = part.answer.value.trim();
        final st = part.status.value;
        CouncilTally? tally;
        for (final t in c.votes) {
          if (t.id == part.id) {
            tally = t;
            break;
          }
        }
        final received = c.ratings
            .where((r) => r.targetId == part.id && r.reviewerId != part.id)
            .toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 6),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(part.color, Colors.white, 0.2)!,
                          part.color,
                        ],
                      ),
                    ),
                    child: Text(
                      boInitial(part.name),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${c.providerName(part.pick.provider)} · ${part.pick.model}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            color: hint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _pill(
                          icon: boStatusIcon(st),
                          label: boStatusLabel(st),
                          color: st == 'error'
                              ? AppColors.error
                              : part.isBusy
                                  ? part.color
                                  : st == 'ready'
                                      ? AppColors.success
                                      : hint,
                        ),
                        if (part.revised.value)
                          _pill(
                            icon: LucideIcons.refreshCw,
                            label: 'revised after debate',
                            color: Dt.accent,
                          ),
                        if (part.usedHelper.value)
                          _pill(
                            icon: LucideIcons.shieldCheck,
                            label: 'via backup ${part.helperName}',
                            color: AppColors.warning,
                          ),
                      ],
                    ),
                    if (part.error.value.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          part.error.value,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            height: 1.4,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                    if (tally != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: part.color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: part.color.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.trophy,
                                size: 18, color: part.color),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Council score',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${tally.percent.toStringAsFixed(1)}%',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: boScoreForeground(
                                  tally.average,
                                  Theme.of(context).brightness ==
                                      Brightness.dark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'avg ${tally.average.toStringAsFixed(1)}/10'
                              '${tally.votes > 0 ? ' · ${tally.votes} votes' : tally.usedReviewFallback ? ' · peer review' : ''}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                color: hint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _sectionTitle(context, 'ANSWER'),
                    const SizedBox(height: 6),
                    if (answer.isEmpty)
                      Text(
                        part.isBusy ? 'Still writing…' : 'No answer yet.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: hint,
                        ),
                      )
                    else
                      _markdown(context, answer),
                    if (part.revised.value &&
                        original.isNotEmpty &&
                        original != answer) ...[
                      const SizedBox(height: 12),
                      _sectionTitle(context, 'ORIGINAL ANSWER'),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: _markdown(context, original, muted: true),
                      ),
                    ],
                    if (part.reply.value.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _sectionTitle(context, 'DEBATE REPLY'),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEC4899).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFEC4899)
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: SelectableText(
                          part.reply.value.trim(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.3,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                    if (received.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _sectionTitle(context, 'PEER MARKS RECEIVED'),
                      const SizedBox(height: 6),
                      for (final r in received)
                        _ratingRow(context, r, _nameOf(r.reviewerId)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
        color: Theme.of(context).hintColor,
      ),
    );
  }

  Widget _pill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _markdown(BuildContext context, String text, {bool muted = false}) {
    final style = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: GoogleFonts.plusJakartaSans(
        fontSize: muted ? 12 : 12.8,
        height: 1.5,
        color: muted ? Theme.of(context).hintColor : null,
      ),
      listBullet: GoogleFonts.plusJakartaSans(fontSize: 12.8, height: 1.5),
    );
    return MarkdownBody(
      data: text,
      selectable: true,
      styleSheet: style,
    );
  }

  Widget _ratingRow(BuildContext context, CouncilRating r, String reviewer) {
    final scoreColor = boScoreColor(r.score);
    final fg = boScoreForeground(
      r.score,
      Theme.of(context).brightness == Brightness.dark,
    );
    final roundLabel = r.round == 'vote' ? 'Final vote' : 'Peer review';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reviewer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (r.viaHelper)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(LucideIcons.shieldCheck,
                      size: 13, color: AppColors.warning),
                ),
              Text(
                roundLabel,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 9.5,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: scoreColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '${r.score.toStringAsFixed(1)}/10',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          if (r.stance.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              boStanceLabel(r.stance),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: r.stance == 'agree'
                    ? AppColors.success
                    : r.stance == 'disagree'
                        ? AppColors.error
                        : AppColors.warning,
              ),
            ),
          ],
          if (r.comment.trim().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              r.comment.trim(),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.8,
                height: 1.42,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.86),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
