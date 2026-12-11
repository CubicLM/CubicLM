import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import 'translator_language_picker.dart';
import 'translator_script_font.dart';

/// Source | swap | target pickers (open the searchable sheet).
/// Shows the detected language while source is Auto.
class TranslatorLangBar extends StatelessWidget {
  final TranslatorController c;
  const TranslatorLangBar({super.key, required this.c});

  TranslatorLanguage? _langOf(String id) {
    for (final l in TranslatorController.languages) {
      if (l.id == id) return l;
    }
    return null;
  }

  Widget _pickerButton(
    BuildContext context, {
    required String label,
    required String valueLabel,
    required String nativeName,
    required String langId,
    required VoidCallback onTap,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    nativeName.isNotEmpty ? nativeName : valueLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: translatorTextStyle(
                      context,
                      langId: langId,
                      text: nativeName.isNotEmpty ? nativeName : valueLabel,
                      fontSize: 13.5,
                      color: onSurface,
                    ),
                  ),
                ),
                Icon(LucideIcons.chevronDown,
                    size: 15, color: Theme.of(context).hintColor),
              ],
            ),
            if (nativeName.isNotEmpty)
              Text(valueLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5, color: Theme.of(context).hintColor)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final src = c.sourceId.value;
      final tgt = c.targetId.value;
      final detected = c.detectedId.value;
      final srcLang = _langOf(src);
      final tgtLang = _langOf(tgt);
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _pickerButton(
                    context,
                    label: 'From',
                    valueLabel:
                        src == 'auto' ? 'Auto-detect' : (srcLang?.label ?? src),
                    nativeName: src == 'auto' ? '' : (srcLang?.nativeName ?? ''),
                    langId: src == 'auto' ? detected : src,
                    onTap: () => showTranslatorLanguagePicker(context, c,
                        isSource: true),
                  ),
                ),
                IconButton(
                  tooltip: c.canSwap
                      ? 'Swap languages'
                      : 'Type text to detect its language, then swap',
                  onPressed: c.canSwap ? c.swap : null,
                  icon: const Icon(LucideIcons.arrowLeftRight, size: 18),
                  color: Dt.accent,
                ),
                Expanded(
                  child: _pickerButton(
                    context,
                    label: 'To',
                    valueLabel: tgtLang?.label ?? tgt,
                    nativeName: tgtLang?.nativeName ?? '',
                    langId: tgt,
                    onTap: () => showTranslatorLanguagePicker(context, c,
                        isSource: false),
                  ),
                ),
              ],
            ),
            if (src == 'auto' && detected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 2),
                child: Text(
                  'Detected: ${TranslatorController.labelOf(detected)}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Dt.accent),
                ),
              ),
            if (c.isSameLanguage)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 2),
                child: Text(
                  'Same language on both sides — swap or pick another target.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Theme.of(context).hintColor),
                ),
              ),
          ],
        ),
      );
    });
  }
}
