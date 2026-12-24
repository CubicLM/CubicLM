import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import 'translator_script_font.dart';

/// Streaming translation output + copy / listen / share / favorite /
/// use-as-input actions.
class TranslatorOutputCard extends StatelessWidget {
  final TranslatorController c;
  const TranslatorOutputCard({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final out = c.output.value;
      final busy = c.translating.value;
      final hasOut = out.trim().isNotEmpty;
      final isFav = hasOut && c.currentIsFavorite;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    TranslatorController.labelOf(c.targetId.value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Dt.accent),
                  ),
                ),
                const Spacer(),
                if (busy)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                IconButton(
                  tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: hasOut ? c.toggleFavoriteCurrent : null,
                  icon: Icon(
                      isFav ? LucideIcons.star : LucideIcons.star,
                      size: 17,
                      color: isFav ? Dt.accent : hint),
                ),
                IconButton(
                  tooltip: 'Listen',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: hasOut ? c.speakOutput : null,
                  icon: Icon(LucideIcons.volume2, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Share translation',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: hasOut ? c.shareOutput : null,
                  icon: Icon(LucideIcons.share2, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Use as input (swap direction)',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: hasOut ? c.useOutputAsInput : null,
                  icon: Icon(LucideIcons.repeat2, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Copy translation',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: hasOut ? c.copyOutput : null,
                  icon: Icon(LucideIcons.copy, size: 17, color: hint),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Directionality(
              textDirection: translatorIsRtl(c.targetId.value)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: SelectableText(
                out.isEmpty
                    ? (busy
                        ? 'translator_translating'.tr
                        : 'translator_output_hint'.tr)
                    : out,
                // Script-aware font: PlusJakartaSans has no Bengali /
                // Arabic / CJK glyphs (tofu boxes) — Noto covers them.
                style: out.isEmpty
                    ? appFont(
                        fontSize: 14, height: 1.55, color: hint)
                    : translatorTextStyle(
                        context,
                        langId: c.targetId.value,
                        text: out,
                        fontSize: 15,
                        height: 1.6,
                      ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
