import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/translator_controller.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/app_ui.dart';
import 'translator_script_font.dart';

/// Source text input + counter + voice / image / document / paste /
/// clear actions and the auto-translate toggle.
class TranslatorInputCard extends StatelessWidget {
  final TranslatorController c;
  const TranslatorInputCard({super.key, required this.c});

  void _showImageSourceSheet(BuildContext context) {
    showAppBottomSheet<void>(
      context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: Text('Scan with camera',
                  style: appFont(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text('Recognize text in a photo, then translate it',
                  style: appFont(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                c.pickImageAndOcr(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.imagePlus),
              title: Text('Pick an image',
                  style: appFont(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text('Recognize text in a saved image',
                  style: appFont(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                c.pickImageAndOcr(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Obx(() {
      final len = c.inputText.value.length;
      final listening = c.isListening.value;
      final auto = c.autoTranslate.value;
      final effSource = c.effectiveSourceId;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          children: [
            Directionality(
              textDirection:
                  translatorIsRtl(effSource) ? TextDirection.rtl : TextDirection.ltr,
              child: TextField(
                controller: c.inputCtrl,
                minLines: 3,
                maxLines: 6,
                maxLength: TranslatorController.maxInputChars,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                    const SizedBox.shrink(),
                // Same script-aware font so Bengali (etc.) input
                // renders instead of tofu while typing.
                style: translatorTextStyle(
                  context,
                  langId: effSource,
                  text: c.inputText.value,
                  fontSize: 14,
                  height: 1.5,
                ),
                decoration: InputDecoration(
                  hintText: 'translator_enter_hint'.tr,
                  hintStyle: appFont(
                      fontSize: 14, color: hint),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('$len / ${TranslatorController.maxInputChars}',
                    style: GoogleFonts.firaCode(fontSize: 10.5, color: hint)),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => c.setAutoTranslate(!auto),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: auto
                          ? Dt.accent.withValues(alpha: 0.14)
                          : Theme.of(context)
                              .dividerColor
                              .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.zap,
                            size: 11, color: auto ? Dt.accent : hint),
                        const SizedBox(width: 3),
                        Text('Auto',
                            style: appFont(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: auto ? Dt.accent : hint)),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: listening ? 'Stop listening' : 'Voice input',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: c.toggleListening,
                  icon: Icon(listening ? LucideIcons.micOff : LucideIcons.mic,
                      size: 17, color: listening ? Dt.accent : hint),
                ),
                IconButton(
                  tooltip: 'Scan text from image',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: () => _showImageSourceSheet(context),
                  icon: Icon(LucideIcons.scanLine, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Translate a document file',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: c.pickDocumentAndTranslate,
                  icon: Icon(LucideIcons.fileText, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Paste',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: c.paste,
                  icon: Icon(LucideIcons.clipboardPaste, size: 17, color: hint),
                ),
                IconButton(
                  tooltip: 'Clear',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: len == 0 ? null : c.clearAll,
                  icon: Icon(LucideIcons.x, size: 17, color: hint),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}
