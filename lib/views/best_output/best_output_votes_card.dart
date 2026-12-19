import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../utils/best_output_engine.dart';
import 'best_output_shared.dart';

/// Final peer-vote percentages: average score × 10, with animated bars.
/// Percentages are NOT normalized to 100% across models.
class BestOutputVotesCard extends StatelessWidget {
  final BestOutputController c;

  const BestOutputVotesCard({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final votes = c.votes.toList();
      if (votes.isEmpty) return const SizedBox.shrink();
      return boCard(
        context,
        children: [
          boHeader(
            context,
            icon: LucideIcons.trophy,
            title: 'Council vote share',
            subtitle:
                'Each percentage is the model’s average peer score × 10 — not normalized to 100%.',
            color: const Color(0xFFF59E0B),
          ),
          const SizedBox(height: 12),
          for (final t in votes) _voteRow(context, isDark, hint, t),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.info, size: 12, color: hint),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Final peer votes decide the score. If a model got no final votes, its peer-review average is used as a fallback.',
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

  Widget _voteRow(
    BuildContext context,
    bool isDark,
    Color hint,
    CouncilTally t,
  ) {
    CouncilParticipant? part;
    for (final p in c.participants) {
      if (p.id == t.id) {
        part = p;
        break;
      }
    }
    if (part == null) return const SizedBox.shrink();
    final p = part;
    final isWinner = c.winnerId.value == t.id && t.percent > 0;
    final hasScore = t.percent > 0;
    final scoreColor = boScoreForeground(t.average, isDark);
    final meta = StringBuffer();
    meta.write('avg ${t.average.toStringAsFixed(1)}/10');
    if (t.votes > 0) {
      meta.write(' · ${t.votes} final vote${t.votes == 1 ? '' : 's'}');
    } else if (t.usedReviewFallback) {
      meta.write(' · peer-review fallback');
    } else {
      meta.write(' · no peer votes');
    }
    if (!p.hasFinal) meta.write(' · did not finish');

    return MergeSemantics(
      child: Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: isWinner
            ? p.color.withValues(alpha: 0.08)
            : Theme.of(context).dividerColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: isWinner
              ? p.color.withValues(alpha: 0.4)
              : Theme.of(context).dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 25,
                child: isWinner
                    ? const Icon(LucideIcons.crown,
                        size: 18, color: Color(0xFFF59E0B))
                    : Text(
                        '#${t.rank}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: hint,
                        ),
                      ),
              ),
              Container(
                width: 29,
                height: 29,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(p.color, Colors.white, 0.22)!,
                      p.color,
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  boInitial(p.name),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (p.usedHelper.value)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              LucideIcons.shieldCheck,
                              size: 12,
                              color: AppColors.warning,
                            ),
                          ),
                        if (isWinner) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              'COUNCIL PICK',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 7.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: const Color(0xFFF59E0B),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      meta.toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        color: hint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${t.percent.toStringAsFixed(1)}%',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: hasScore ? p.color : hint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.28),
                    ),
                  ),
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: (t.percent / 100).clamp(0.0, 1.0).toDouble(),
                      ),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, __) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: value,
                          heightFactor: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  p.color,
                                  Color.lerp(p.color, scoreColor, 0.6)!,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
