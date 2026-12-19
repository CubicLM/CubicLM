import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../utils/best_output_engine.dart';
import '../../widgets/app_ui.dart';
import 'best_output_shared.dart';

/// Pairwise rating matrix: every reviewer (row) against every target (column)
/// with its 0–10 mark. Tap a mark to read the full named critique.
class BestOutputRatingsCard extends StatefulWidget {
  final BestOutputController c;

  const BestOutputRatingsCard({super.key, required this.c});

  @override
  State<BestOutputRatingsCard> createState() => _BestOutputRatingsCardState();
}

class _BestOutputRatingsCardState extends State<BestOutputRatingsCard> {
  static const double _labelWidth = 104;
  static const double _cellWidth = 66;

  String? _manualRound;

  String _resolveRound(List<CouncilRating> review, List<CouncilRating> vote) {
    if (_manualRound == 'review' && review.isNotEmpty) return 'review';
    if (_manualRound == 'vote' && vote.isNotEmpty) return 'vote';
    return vote.isNotEmpty ? 'vote' : 'review';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final all = c.ratings.toList();
      if (all.isEmpty) return const SizedBox.shrink();
      final parts = c.participants.toList();
      if (parts.isEmpty) return const SizedBox.shrink();
      final review = all.where((r) => r.round == 'review').toList();
      final vote = all.where((r) => r.round == 'vote').toList();
      final round = _resolveRound(review, vote);
      final list = round == 'vote' ? vote : review;
      final byReviewer = <String, Map<String, CouncilRating>>{};
      for (final r in list) {
        byReviewer.putIfAbsent(r.reviewerId, () => {})[r.targetId] = r;
      }
      final roundColor =
          round == 'vote' ? AppColors.success : const Color(0xFF38BDF8);
      final roundLabel = round == 'vote' ? 'Final vote' : 'Peer review';

      return boCard(
        context,
        children: [
          boHeader(
            context,
            icon: LucideIcons.scale,
            title: 'Peer rating matrix',
            subtitle:
                'Each row rates the models across the top. Tap any score to read the named critique.',
            color: roundColor,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: roundColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: roundColor.withValues(alpha: 0.3)),
              ),
              child: Text(
                '$roundLabel · ${list.length} mark${list.length == 1 ? '' : 's'}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: roundColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                _roundTab(
                  context,
                  label: 'Peer review',
                  count: review.length,
                  selected: round == 'review',
                  enabled: review.isNotEmpty,
                  color: const Color(0xFF38BDF8),
                  onTap: () => setState(() => _manualRound = 'review'),
                ),
                _roundTab(
                  context,
                  label: 'Final vote',
                  count: vote.length,
                  selected: round == 'vote',
                  enabled: vote.isNotEmpty,
                  color: AppColors.success,
                  onTap: () => setState(() => _manualRound = 'vote'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: _labelWidth,
                      height: 52,
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.scale, size: 11, color: hint),
                              const SizedBox(width: 4),
                              Text(
                                'RATER  →',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: hint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (final p in parts)
                      SizedBox(
                        width: _cellWidth,
                        height: 52,
                        child: Tooltip(
                          message: p.name,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                width: 21,
                                height: 21,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.color.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: p.color.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  boInitial(p.name),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.color,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 8.1,
                                  fontWeight: FontWeight.w700,
                                  height: 1.05,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final reviewer in parts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: _labelWidth,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: reviewer.color.withValues(
                                        alpha: 0.18),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    boInitial(reviewer.name),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: reviewer.color,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    reviewer.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w700,
                                      height: 1.12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (final target in parts)
                          SizedBox(
                            width: _cellWidth,
                            child: _cell(
                              context,
                              reviewer: reviewer,
                              target: target,
                              rating: byReviewer[reviewer.id]?[target.id],
                              isDark: isDark,
                              hint: hint,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(LucideIcons.messageSquare, size: 12, color: hint),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Tap a score for the full critique. “self” marks are never rated.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    height: 1.35,
                    color: hint,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    });
  }

  Widget _roundTab(
    BuildContext context, {
    required String label,
    required int count,
    required bool selected,
    required bool enabled,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected
                    ? color.withValues(alpha: 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : Theme.of(context).hintColor,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? color.withValues(alpha: 0.2)
                        : Theme.of(context).dividerColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$count',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? color : Theme.of(context).hintColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(
    BuildContext context, {
    required CouncilParticipant reviewer,
    required CouncilParticipant target,
    required CouncilRating? rating,
    required bool isDark,
    required Color hint,
  }) {
    if (rating == null) {
      final isSelf = reviewer.id == target.id;
      return Semantics(
        label: isSelf
            ? '${reviewer.name} does not rate itself'
            : '${reviewer.name} did not rate ${target.name}',
        child: Container(
        height: 32,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          isSelf ? 'self' : '—',
          style: GoogleFonts.plusJakartaSans(
            fontSize: isSelf ? 8.5 : 11,
            fontWeight: FontWeight.w700,
            fontStyle: isSelf ? FontStyle.italic : FontStyle.normal,
            color: hint.withValues(alpha: 0.8),
          ),
        ),
        ),
      );
    }
    final scoreColor = boScoreColor(rating.score);
    final fg = boScoreForeground(rating.score, isDark);
    final scoreText = rating.score.toStringAsFixed(1);
    return Semantics(
      button: true,
      label:
          '${reviewer.name} rated ${target.name} $scoreText out of 10'
          '. Tap to read the critique.',
      child: Tooltip(
      message:
          '${reviewer.name} → ${target.name}: $scoreText/10'
          '${rating.comment.trim().isNotEmpty ? '\nTap to read the critique' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _showCritiqueSheet(
              context,
              rating: rating,
              reviewer: reviewer,
              target: target,
            ),
            child: Container(
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scoreColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: scoreColor.withValues(alpha: 0.42),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (rating.viaHelper)
                    const Padding(
                      padding: EdgeInsets.only(right: 2),
                      child: Icon(
                        LucideIcons.shieldCheck,
                        size: 9,
                        color: AppColors.warning,
                      ),
                    ),
                  Text(
                    scoreText,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  if (rating.comment.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Icon(
                        LucideIcons.messageSquare,
                        size: 8.5,
                        color: fg.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  void _showCritiqueSheet(
    BuildContext context, {
    required CouncilRating rating,
    required CouncilParticipant reviewer,
    required CouncilParticipant target,
  }) {
    final scoreColor = boScoreColor(rating.score);
    final isVote = rating.round == 'vote';
    final roundColor = isVote ? AppColors.success : const Color(0xFF38BDF8);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = boScoreForeground(rating.score, isDark);
    showAppBottomSheet<void>(
      context,
      builder: (ctx) {
        final hint = Theme.of(ctx).hintColor;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 6),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: roundColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        isVote ? LucideIcons.vote : LucideIcons.scale,
                        size: 18,
                        color: roundColor,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isVote ? 'Final vote critique' : 'Peer review',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${reviewer.name} rated ${target.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              color: hint,
                            ),
                          ),
                        ],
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scoreColor.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scoreColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              rating.score.toStringAsFixed(1),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1,
                                color: fg,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 3, top: 8),
                              child: Text(
                                '/10',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: hint,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (rating.stance.isNotEmpty)
                                    _tag(
                                      ctx,
                                      boStanceLabel(rating.stance),
                                      rating.stance == 'agree'
                                          ? AppColors.success
                                          : rating.stance == 'disagree'
                                              ? AppColors.error
                                              : AppColors.warning,
                                    ),
                                  _tag(
                                    ctx,
                                    isVote ? 'Final vote' : 'Peer review',
                                    roundColor,
                                  ),
                                  if (rating.viaHelper)
                                    _tag(
                                      ctx,
                                      'via backup ${reviewer.helperName}',
                                      AppColors.warning,
                                      icon: LucideIcons.shieldCheck,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'CRITIQUE',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: hint,
                        ),
                      ),
                      const SizedBox(height: 7),
                      if (rating.comment.trim().isEmpty)
                        Text(
                          'No written critique — score only.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: hint,
                            fontStyle: FontStyle.italic,
                          ),
                        )
                      else
                        SelectableText(
                          rating.comment.trim(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.2,
                            height: 1.5,
                          ),
                        ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(ctx)
                              .dividerColor
                              .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${reviewer.name} (${reviewer.pick.model})\n'
                          '  reviewed ${target.name} (${target.pick.model})',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            height: 1.45,
                            color: hint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tag(
    BuildContext context,
    String label,
    Color color, {
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
