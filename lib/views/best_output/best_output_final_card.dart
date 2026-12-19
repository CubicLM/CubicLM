import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/best_output_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import 'best_output_shared.dart';

/// Final merged answer: streamed live while the top-rated model writes it,
/// then copyable / shareable once complete.
class BestOutputFinalCard extends StatelessWidget {
  final BestOutputController c;

  const BestOutputFinalCard({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final text = c.finalText.value;
      final running = c.running.value;
      final finalizing = c.phase.value == 'finalizing';
      final streaming = running && finalizing && !c.finalDone.value;
      final visible = text.trim().isNotEmpty || streaming;
      if (!visible) return const SizedBox.shrink();

      final isDark = Theme.of(context).brightness == Brightness.dark;
      final hint = Theme.of(context).hintColor;
      final note = c.finalNote.value.trim();
      final fallback = note.toLowerCase().contains('unavailable');
      final badgeColor = streaming
          ? Dt.accent
          : fallback
              ? AppColors.warning
              : AppColors.success;
      final badgeLabel = streaming
          ? 'WRITING'
          : fallback
              ? 'FALLBACK'
              : 'CONSENSUS';
      final by = c.finalByLabel.value.trim();

      return boCard(
        context,
        children: [
          boHeader(
            context,
            icon: LucideIcons.sparkles,
            title: 'Final consensus answer',
            subtitle: note.isNotEmpty
                ? note
                : 'Merging the strongest points from every model.',
            color: Dt.accent,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: badgeColor.withValues(alpha: 0.32)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (streaming)
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: badgeColor,
                      ),
                    )
                  else
                    Icon(
                      fallback ? LucideIcons.alertTriangle : LucideIcons.checkCircle2,
                      size: 11,
                      color: badgeColor,
                    ),
                  const SizedBox(width: 4),
                  Text(
                    badgeLabel,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: badgeColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: fallback
                    ? AppColors.warning.withValues(alpha: 0.28)
                    : Theme.of(context).dividerColor.withValues(alpha: 0.4),
              ),
            ),
            child: text.trim().isEmpty
                ? Row(
                    children: [
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Dt.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          by.isNotEmpty
                              ? '$by is merging every model’s best points…'
                              : 'The top-rated model is writing the merged answer…',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            height: 1.4,
                            color: hint,
                          ),
                        ),
                      ),
                    ],
                  )
                : MarkdownBody(
                    data: text,
                    selectable: true,
                    styleSheet: _markdownStyle(context, isDark, hint),
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (by.isNotEmpty)
                      Text(
                        'By $by',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      streaming
                          ? 'Streaming final answer…'
                          : 'Merged from every answer, critique and vote.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        color: hint,
                      ),
                    ),
                  ],
                ),
              ),
              if (text.trim().isNotEmpty && !streaming) ...[
                IconButton(
                  tooltip: 'Copy final answer',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _copy(context, text),
                  icon: const Icon(LucideIcons.copy, size: 17),
                ),
                IconButton(
                  tooltip: 'Share final answer',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _share(text),
                  icon: const Icon(LucideIcons.share2, size: 17),
                ),
              ],
            ],
          ),
        ],
      );
    });
  }

  MarkdownStyleSheet _markdownStyle(
    BuildContext context,
    bool isDark,
    Color hint,
  ) {
    final color = Theme.of(context).colorScheme.onSurface;
    final base = GoogleFonts.sourceSerif4(
      fontSize: 14.8,
      height: 1.55,
      color: color,
    );
    final codeBg = isDark ? AppColors.surface : const Color(0xFFF3EEE5);
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: base,
      pPadding: const EdgeInsets.only(bottom: 10),
      h1: base.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        height: 1.28,
      ),
      h2: base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        height: 1.28,
      ),
      h3: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      strong: base.copyWith(fontWeight: FontWeight.w700),
      em: base.copyWith(fontStyle: FontStyle.italic),
      listBullet: base,
      listIndent: 22,
      code: GoogleFonts.firaCode(fontSize: 12.2, color: color),
      codeblockDecoration: BoxDecoration(
        color: codeBg,
        borderRadius: BorderRadius.circular(10),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      blockquote: base.copyWith(color: hint, fontSize: 13.6),
      blockquoteDecoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.03),
        border: const Border(
          left: BorderSide(color: Dt.accent, width: 3),
        ),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
      ),
      blockquotePadding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text.trim()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Final answer copied'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _share(String text) async {
    try {
      await Share.share(text.trim(), subject: 'CubicLM Best Artificial Output');
    } catch (_) {}
  }
}
