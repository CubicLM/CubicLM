part of 'best_output_pipeline.dart';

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
