import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/model_switcher_sheet.dart';
import 'translator_model_notice.dart';

/// Active-model strip — the SAME Local/Cloud switcher as the chat
/// composer pill (`showModelSwitcherSheet`, seeded from the global
/// inference mode). Tapping the name switches between downloaded local
/// models and cloud providers/models. In cloud mode translation runs
/// through the configured cloud provider; in local mode on-device,
/// fully offline.
class TranslatorModelStrip extends StatelessWidget {
  final TranslatorController c;
  const TranslatorModelStrip({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Register the global mode so switching in chat (or here) rebuilds.
      try {
        Get.find<SettingsController>().inferenceMode.value;
      } catch (_) {}
      final isCloud = c.isCloudMode;
      final ready = c.activeModelReady;
      final warning = c.modelSuitabilityWarning;
      final box = BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
      );

      if (ready) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: box,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        color: AppColors.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => showModelSwitcherSheet(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                c.activeModelName.isEmpty
                                    ? (isCloud
                                        ? 'Cloud model ready'
                                        : 'Local model ready')
                                    : c.activeModelName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.firaCode(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.chevronDown,
                                size: 14, color: Theme.of(context).hintColor),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: isCloud
                          ? Dt.accent.withValues(alpha: 0.14)
                          : Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(isCloud ? 'CLOUD' : 'LOCAL',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: isCloud
                                ? Dt.accent
                                : Theme.of(context).hintColor)),
                  ),
                  IconButton(
                    tooltip: 'Which model works for translation?',
                    onPressed: () => showTranslatorModelNotice(context, c),
                    icon: Icon(LucideIcons.info,
                        size: 15, color: Theme.of(context).hintColor),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                        minWidth: 36, minHeight: 36),
                  ),
                ],
              ),
              if (warning != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 16),
                  child: Text(warning,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          height: 1.35,
                          color: AppColors.warning)),
                ),
            ],
          ),
        );
      }

      // Not ready in the active mode: cloud not configured, or no local
      // model loaded. Either way the switcher sheet is the fix — same
      // as chat — with the Hub as a secondary path to download models.
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: box,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(LucideIcons.download,
                  color: AppColors.warning, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                            isCloud
                                ? 'Cloud model not configured'
                                : 'No model ready for translation',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5, fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: 'Which model works for translation?',
                        onPressed: () =>
                            showTranslatorModelNotice(context, c),
                        icon: Icon(LucideIcons.info,
                            size: 15, color: Theme.of(context).hintColor),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                            minWidth: 36, minHeight: 36),
                      ),
                    ],
                  ),
                  Text(
                      isCloud
                          ? 'Pick a cloud provider + model in Switch model (same switcher as chat), or switch back to a local model.'
                          : 'Load a local all-language model (~1 GB), or switch to a cloud model — tap Switch model.',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          height: 1.4,
                          color: Theme.of(context).hintColor)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () => showModelSwitcherSheet(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: Dt.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          textStyle: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Switch model'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: c.openModelHub,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text('Open Hub',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Dt.accent)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
