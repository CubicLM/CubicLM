part of 'best_output_pipeline.dart';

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

