import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import 'best_output_shared.dart';

/// All council answers in one section: live streaming previews, revised final
/// answers, debate replies and backup-takeover notices.
class BestOutputAnswersSection extends StatelessWidget {
  final BestOutputController c;

  const BestOutputAnswersSection({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final parts = c.participants.toList();
      if (parts.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(LucideIcons.messagesSquare,
                      size: 16, color: Dt.accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Answers & debate',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Every model’s answer, revised final answer and reply to critics. Tap a model to expand.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          height: 1.35,
                          color: hint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final p in parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _AnswerTile(c: c, participant: p),
            ),
        ],
      );
    });
  }
}

class _AnswerTile extends StatefulWidget {
  final BestOutputController c;
  final CouncilParticipant participant;

  const _AnswerTile({required this.c, required this.participant});

  @override
  State<_AnswerTile> createState() => _AnswerTileState();
}

class _AnswerTileState extends State<_AnswerTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final p = widget.participant;
    return Obx(() {
      final hint = Theme.of(context).hintColor;
      final st = p.status.value;
      final busy = p.isBusy;
      final error = p.error.value.trim();
      final original = p.answer.value.trim();
      final finalText = p.finalAnswer.value.trim();
      final shown = finalText.isNotEmpty ? finalText : original;
      final revised = p.revised.value && original.isNotEmpty && finalText.isNotEmpty;
      final reply = p.reply.value.trim();
      final statusColor = st == 'error'
          ? AppColors.error
          : busy
              ? p.color
              : st == 'ready'
                  ? AppColors.success
                  : hint;

      return Material(
        color: Theme.of(context).cardColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: st == 'error'
                ? AppColors.error.withValues(alpha: 0.34)
                : busy
                    ? p.color.withValues(alpha: 0.35)
                    : Theme.of(context).dividerColor.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 33,
                          height: 33,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color.lerp(p.color, Colors.white, 0.22)!,
                                p.color,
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
                        const SizedBox(width: 9),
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
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  if (p.usedHelper.value)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(
                                        LucideIcons.shieldCheck,
                                        size: 13,
                                        color: AppColors.warning,
                                      ),
                                    ),
                                  if (revised)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(
                                        LucideIcons.refreshCw,
                                        size: 11,
                                        color: Dt.accent,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 1),
                              Text(
                                c.pickLabel(p.pick),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (busy)
                                SizedBox(
                                  width: 9,
                                  height: 9,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: statusColor,
                                  ),
                                )
                              else
                                Icon(
                                  boStatusIcon(st),
                                  size: 10,
                                  color: statusColor,
                                ),
                              const SizedBox(width: 4),
                              Text(
                                boStatusLabel(st),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _expanded
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 17,
                          color: hint,
                        ),
                      ],
                    ),
                    if (!_expanded) ...[
                      const SizedBox(height: 8),
                      if (shown.isNotEmpty)
                        Text(
                          shown,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            height: 1.42,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.78),
                          ),
                        )
                      else if (error.isNotEmpty)
                        Text(
                          error,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            height: 1.35,
                            color: AppColors.error,
                          ),
                        )
                      else
                        Text(
                          busy
                              ? '${p.name} is writing…'
                              : 'No answer yet — tap to open.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: hint,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      if (p.usedHelper.value || (revised && reply.isNotEmpty)) ...[
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            if (p.usedHelper.value)
                              _miniTag(
                                'Backup ${p.helperName} took over',
                                AppColors.warning,
                                icon: LucideIcons.shieldCheck,
                              ),
                            if (revised)
                              _miniTag(
                                'Revised after debate',
                                Dt.accent,
                                icon: LucideIcons.refreshCw,
                              ),
                            if (reply.isNotEmpty)
                              _miniTag(
                                'Replied to critics',
                                const Color(0xFFEC4899),
                                icon: LucideIcons.messageSquare,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Divider(
                      height: 1,
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.45),
                    ),
                    if (p.usedHelper.value) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(LucideIcons.shieldCheck,
                                size: 15, color: AppColors.warning),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                '${p.name} failed mid-run, so backup ${p.helperName} took over as ${p.name} and continues all later steps.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.2,
                                  height: 1.4,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.86),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (error.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Text(
                          error,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            height: 1.4,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 11),
                    if (revised) ...[
                      _sectionLabel(context, 'FINAL ANSWER · REVISED AFTER DEBATE'),
                      const SizedBox(height: 5),
                      _markdown(context, finalText),
                      const SizedBox(height: 12),
                      _sectionLabel(context, 'ORIGINAL ANSWER'),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: _markdown(context, original, muted: true),
                      ),
                    ] else ...[
                      _sectionLabel(
                        context,
                        p.hasFinal ? 'FINAL ANSWER' : 'ANSWER',
                      ),
                      const SizedBox(height: 5),
                      if (shown.isNotEmpty)
                        _markdown(context, shown)
                      else if (busy)
                        Row(
                          children: [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: p.color,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${p.name} is still writing its answer…',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: hint,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          error.isNotEmpty
                              ? 'No answer was produced before the error.'
                              : 'No answer was produced.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: hint,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                    if (reply.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _sectionLabel(context, 'REPLY TO CRITICS'),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFEC4899).withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFEC4899)
                                .withValues(alpha: 0.24),
                          ),
                        ),
                        child: MarkdownBody(
                          data: reply,
                          selectable: true,
                          styleSheet: MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: GoogleFonts.plusJakartaSans(
                              fontSize: 12.3,
                              height: 1.45,
                            ),
                            listBullet: GoogleFonts.plusJakartaSans(
                              fontSize: 12.3,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
        color: Theme.of(context).hintColor,
      ),
    );
  }

  Widget _markdown(BuildContext context, String text, {bool muted = false}) {
    final hint = Theme.of(context).hintColor;
    final base = GoogleFonts.plusJakartaSans(
      fontSize: muted ? 12 : 12.8,
      height: 1.5,
      color: muted
          ? hint
          : Theme.of(context)
              .colorScheme
              .onSurface
              .withValues(alpha: 0.9),
    );
    return MarkdownBody(
      data: text,
      selectable: true,
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: base,
        pPadding: const EdgeInsets.only(bottom: 7),
        strong: base.copyWith(fontWeight: FontWeight.w800),
        em: base.copyWith(fontStyle: FontStyle.italic),
        listBullet: base,
        code: GoogleFonts.firaCode(fontSize: muted ? 11.4 : 12, color: base.color),
      ),
    );
  }

  Widget _miniTag(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 9.5, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
