import 'dart:io' show Platform;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_markdown_latex/flutter_markdown_latex.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:markdown/markdown.dart' as md;
import '../../controllers/chat_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../controllers/vision_live_controller.dart';
import '../../core/colors.dart';
import '../../ffi/sd_ffi_bindings.dart';
import '../../services/local_image_service.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/attachment_preview.dart';
import '../../widgets/model_switcher_sheet.dart';
import 'chat_widgets.dart';
import 'chat_bars.dart';
import 'template_sheets.dart';

/// Chat composer input bar + model label.
/// Extracted from views/chat_view.dart.

ChatController get _c => Get.find<ChatController>();

/// Desktop paste shortcut (Ctrl/Cmd+V) target.
class _PasteIntent extends Intent {
  const _PasteIntent();
}

/// Pastes clipboard text into the composer. Huge pastes become a file
/// attachment instead (toggle in App Settings) — GPT-style.
Future<void> _pasteFromClipboard() async {
  try {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty) return;
    if (await _c.handlePastedText(text)) return;
    // Normal insert at the cursor.
    final ctrl = _c.textController;
    final cur = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.start >= 0 ? sel.start : cur.length;
    final end = sel.end >= 0 ? sel.end : cur.length;
    ctrl.text = cur.replaceRange(start, end, text);
    ctrl.selection = TextSelection.collapsed(offset: start + text.length);
    _c.inputText.value = ctrl.text;
  } catch (_) {}
}

Widget inputBar(BuildContext context, bool isDark) {
  return SafeArea(
    top: false,
    child: DropTarget(
      onDragDone: (details) {
        if (details.files.isNotEmpty) {
          final file = details.files.first;
          _c.handleFile(file.path, file.name);
        }
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Slash Command Autocomplete Overlay
        Obx(() {
          if (!_c.showSlashMenu.value || _c.filteredSlashCommands.isEmpty) {
            return const SizedBox.shrink();
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surface : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: _c.filteredSlashCommands.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
              itemBuilder: (ctx, index) {
                final entry = _c.filteredSlashCommands[index];
                return ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      LucideIcons.terminal,
                      size: 14,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    entry.key,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  subtitle: Text(
                    entry.value,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.textSecondary
                          : Dt.textSecondary,
                    ),
                  ),
                  onTap: () => _c.selectSlashCommand(entry.key),
                );
              },
            ),
          );
        }),
        // @mention File Autocomplete Overlay
        Obx(() {
          if (!_c.showMentionMenu.value || _c.filteredMentionFiles.isEmpty) {
            return const SizedBox.shrink();
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surface : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: _c.filteredMentionFiles.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
              itemBuilder: (ctx, index) {
                final path = _c.filteredMentionFiles[index];
                final fileName = path.split(Platform.pathSeparator).last;
                return ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      LucideIcons.fileText,
                      size: 14,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    '@$fileName',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  subtitle: Text(
                    path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.textSecondary
                          : Dt.textSecondary,
                    ),
                  ),
                  onTap: () => _c.selectMentionFile(path),
                );
              },
            ),
          );
        }),
        // LaTeX Real-time Preview
        Obx(() {
          final text = _c.latexPreviewText.value;
          if (text.isEmpty) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? AppColors.surface : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.sigma, size: 12, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('Math Preview', 
                      style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  ],
                ),
                const SizedBox(height: 8),
                MarkdownBody(
                  data: text,
                  builders: {
                    'latex': LatexElementBuilder(
                      textStyle: GoogleFonts.plusJakartaSans(color: isDark ? Colors.white : Colors.black),
                    ),
                  },
                  extensionSet: md.ExtensionSet(
                    [LatexBlockSyntax()],
                    [LatexInlineSyntax()],
                  ),
                ),
              ],
            ),
          );
        }),
        // Attachment preview
        Obx(() {
          final attachments = _c.selectedAttachments;
          if (attachments.isNotEmpty) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(attachments.length, (index) {
                    final att = attachments[index];
                    final isImg = att.mimeType.startsWith('image/');
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: AttachmentPreview(
                        fileName: att.displayName,
                        fileType: isImg ? 'image' : 'file',
                        fileSize: att.sizeBytes > 0 ? att.sizeBytes : null,
                        imagePath: isImg ? att.absolutePath : null,
                        compact: true,
                        onRemove: () => _c.removeAttachmentAt(index),
                      ),
                    );
                  }),
                ),
              ),
            );
          }
          final name = _c.selectedFileName.value;
          if (name == null) return const SizedBox.shrink();
          return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AttachmentPreview(
                fileName: name,
                fileType: _c.selectedFileType.value,
                fileSize: _c.selectedFileSize.value > 0
                    ? _c.selectedFileSize.value
                    : null,
                imagePath: _c.selectedImagePath.value,
                imageBase64: _c.selectedImageBase64.value,
                onRemove: () {
                  _c.clearImage();
                  _c.clearFile();
                  _c.clearAttachments();
                },
              ));
        }),
        // Web URL preview pills — shows chips for https:// links in input
        Obx(() {
          final text = _c.inputText.value;
          final urlRegExp = RegExp(r'https?://[^\s]+');
          final urls = urlRegExp
              .allMatches(text)
              .map((m) => m.group(0)!)
              .toSet()
              .toList();
          if (urls.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: urls.map((url) {
                String domain;
                try {
                  final cleanUrl =
                      url.replaceAll(RegExp(r'[.,;:!?\)\]]+$'), '');
                  domain = Uri.parse(cleanUrl).host.replaceFirst('www.', '');
                  if (domain.isEmpty) domain = cleanUrl;
                } catch (_) {
                  domain = url;
                }
                final displayDomain =
                    domain.length > 28 ? '${domain.substring(0, 28)}…' : domain;
                final faviconUrl =
                    'https://www.google.com/s2/favicons?domain=$domain&sz=32';
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Image.network(
                            faviconUrl,
                            width: 14,
                            height: 14,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                                LucideIcons.globe,
                                size: 10,
                                color: Color(0xFF3B82F6)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          displayDomain,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : Dt.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          final current = _c.textController.text;
                          final updated = current
                              .replaceAll(url, '')
                              .replaceAll(RegExp(r'\s{2,}'), ' ')
                              .trim();
                          _c.textController.text = updated;
                          _c.textController.selection =
                              TextSelection.collapsed(offset: updated.length);
                          _c.inputText.value = updated;
                        },
                        child: Icon(
                          LucideIcons.x,
                          size: 14,
                          color: isDark
                              ? AppColors.textSecondary
                              : Dt.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          );
        }),
        // STT listening indicator
        Obx(() {
          if (!_c.isListening.value) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const PulsingDot(),
                const SizedBox(width: 10),
                Text('chat_listening_hint'.tr,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.error,
                        fontWeight: FontWeight.w700)),
              ]),
            ),
          );
        }),
        // Image Gen Settings
        Obx(() {
          final settings = Get.find<SettingsController>();
          final localImage = Get.find<LocalImageService>();
          if (settings.inferenceMode.value != 'local' ||
              !localImage.isModelLoaded.value) {
            return const SizedBox.shrink();
          }
          final steps = settings.imageSteps.value;
          final size = settings.imageGenSize.value;
          final sizeLabel = size == 0 ? 'Auto' : '${size}px';
          final backend = localImage.currentBackend.value;
          final backendLabel = backend == Backend.cpu
              ? 'CPU'
              : backend.displayName.split(' ').first.toUpperCase();
          final accent =
              backend == Backend.cpu ? AppColors.warning : AppColors.success;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            size: 14, color: accent),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Generation Mode · $steps steps · $sizeLabel · $backendLabel',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  height: 34,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surface : Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                        color: isDark
                            ? AppColors.border
                            : AppColors.borderLightMode),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StepButton(
                        icon: Icons.remove_rounded,
                        enabled: steps > 1,
                        onTap: () => settings.setImageSteps(steps - 1),
                      ),
                      Text(
                        steps.toString(),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: isDark ? Colors.white : Colors.black,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      StepButton(
                        icon: Icons.add_rounded,
                        enabled: steps < 20,
                        onTap: () => settings.setImageSteps(steps + 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Dt.card,
            borderRadius: BorderRadius.circular(Dt.rComposer),
            border: isDark
                ? Border.all(color: Colors.white.withValues(alpha: 0.08))
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              )
            ],
          ),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Dismissible upsell pill (inside card, per reference) ──
                Obx(() {
                  final s = Get.find<SettingsController>();
                  if (s.composerUpsellDismissed.value) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Dt.pillMuted,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Text('chat_unlock_models'.tr,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.textSecondary
                                      : Dt.textSecondary)),
                        ),
                        GestureDetector(
                          onTap: () {
                            Get.find<HomeController>().changeTab(1);
                          },
                          child: Text('chat_add_api_keys'.tr,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Dt.link)),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: s.dismissComposerUpsell,
                          child: const Icon(LucideIcons.x,
                              size: 14, color: Dt.textSecondary),
                        ),
                      ]),
                    ),
                  );
                }),
                // ── Token usage indicator (composer placement) ──
                Obx(() {
                  if (!showContextAt(ContextWindowStyle.composer)) {
                    return const SizedBox.shrink();
                  }
                  final data = readContextWindow();
                  if (data == null || !data.isLocal) {
                    return const SizedBox.shrink();
                  }
                  final percent = data.progress;
                  final color = percent > 0.9
                      ? AppColors.error
                      : (percent > 0.7 ? AppColors.warning : AppColors.primary);

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                                'Context: ${data.used}/${data.total} tokens',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: color)),
                            const Spacer(),
                            Text('${(percent * 100).toInt()}%',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: color)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: percent,
                            minHeight: 2,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.black.withValues(alpha: 0.05),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                // ── Text field: full-width, ABOVE the controls row (cursor starts here) ──
                // Enter = send, Shift+Enter = newline
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                  child: KeyboardListener(
                    focusNode: _c.composerKeyboardFocusNode,
                    onKeyEvent: (event) {
                      if (event is KeyDownEvent &&
                          event.logicalKey == LogicalKeyboardKey.enter &&
                          !HardwareKeyboard.instance.isShiftPressed) {
                        // Prevent the newline from being inserted
                        final text = _c.textController.text.trim();
                        if (text.isNotEmpty ||
                            _c.selectedFileName.value != null) {
                          // Remove trailing newline that may have been inserted
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            final current = _c.textController.text;
                            if (current.endsWith('\n')) {
                              _c.textController.text = current.trimRight();
                              _c.inputText.value = _c.textController.text;
                            }
                            _c.sendMessage();
                          });
                        }
                      }
                    },
                    child: Shortcuts(
                      shortcuts: const {
                        SingleActivator(LogicalKeyboardKey.keyV,
                            control: true): _PasteIntent(),
                        SingleActivator(LogicalKeyboardKey.keyV, meta: true):
                            _PasteIntent(),
                      },
                      child: Actions(
                        actions: {
                          _PasteIntent: CallbackAction<_PasteIntent>(
                            onInvoke: (_) => _pasteFromClipboard(),
                          ),
                        },
                        child: TextField(
                      focusNode: _c.composerFocusNode,
                      controller: _c.textController,
                      onChanged: (v) {
                        _c.inputText.value = v;
                        _c.updateSlashCommandFilter(v);
                        _c.updateMentionFilter(v);
                      },
                      maxLines: 6,
                      minLines: 1,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          height: 1.35,
                          color:
                              isDark ? AppColors.textPrimary : Dt.textPrimary,
                          fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'chat_composer_hint'.tr,
                        hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            color: Dt.textPlaceholder,
                            fontWeight: FontWeight.w500),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 10),
                        isDense: true,
                        fillColor: Colors.transparent,
                      ),
                      contextMenuBuilder:
                          (context, editableTextState) {
                        // Swap the default Paste item for one that
                        // auto-converts huge pastes to a file.
                        final items = editableTextState
                            .contextMenuButtonItems
                            .map((b) => b.type ==
                                    ContextMenuButtonType.paste
                                ? ContextMenuButtonItem(
                                    label: b.label,
                                    onPressed: _pasteFromClipboard,
                                  )
                                : b)
                            .toList();
                        return AdaptiveTextSelectionToolbar.buttonItems(
                          anchors:
                              editableTextState.contextMenuAnchors,
                          buttonItems: items,
                        );
                      },
                        ),
                      ),
                    ),
                  ),
                ),
                // ── Controls row: + / model pill / tools … mic / send ──
                // Tools stay inline in a horizontal scroll (never a 3-dot
                // menu): visibility is the user's choice via the + sheet
                // or Settings › Composer. Scroll prevents overflow on
                // narrow phones no matter how many tools are enabled.
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  // "+" opens the Add-to-Chat sheet (attachments, web access)
                  AppCircleButton(
                    icon: LucideIcons.plus,
                    tooltip: 'chat_add_to_chat'.tr,
                    onTap: () => showAddToChatSheet(
                      context,
                      isDark: isDark,
                      onCamera: _c.takePhoto,
                      onImage: _c.pickImage,
                      onFile: _c.pickFile,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Model selector pill — flexible width, ellipsized by AppModelPill.
                  Flexible(
                    child: Obx(() => AppModelPill(
                          label: composerModelLabel(),
                          onTap: () => showModelSwitcherSheet(context),
                        )),
                  ),
                  const SizedBox(width: 4),
                  // Tool icons: inline scroll, no overflow menu.
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                  Obx(() {
                    final s = Get.find<SettingsController>();
                    // Read FIRST: returning with zero Rx reads trips
                    // GetX's empty-scope error.
                    final show = s.showWebAccess.value;
                    if (!show) {
                      return const SizedBox.shrink();
                    }
                    final enabled = s.webFetchEnabled.value;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: Dt.composerToolGap),
                        AppCircleButton(
                          icon: LucideIcons.globe,
                          tooltip: 'chat_web_access'.tr,
                          iconColor:
                              enabled ? Theme.of(context).primaryColor : null,
                          onTap: () => s.setWebFetchEnabled(!enabled),
                        ),
                      ],
                    );
                  }),
                  Obx(() {
                    final s = Get.find<SettingsController>();
                    // Read FIRST (see web-access Obx above): avoids the
                    // empty reactive scope.
                    final show = s.showDeepSearch.value;
                    if (!show) {
                      return const SizedBox.shrink();
                    }
                    final enabled = _c.isSearchMode.value;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: Dt.composerToolGap),
                        AppCircleButton(
                          icon: LucideIcons.search,
                          tooltip: 'chat_deep_search'.tr,
                          iconColor:
                              enabled ? Theme.of(context).primaryColor : null,
                          onTap: () => _c.isSearchMode.value = !enabled,
                        ),
                      ],
                    );
                  }),
                  Obx(() {
                    final s = Get.find<SettingsController>();
                    // Read FIRST (see web-access Obx above): avoids the
                    // empty reactive scope.
                    final show = s.showLiveVision.value;
                    if (!show) {
                      return const SizedBox.shrink();
                    }
                    final vision = Get.find<VisionLiveController>();
                    final enabled = vision.isLive.value;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: Dt.composerToolGap),
                        AppCircleButton(
                          icon: LucideIcons.video,
                          tooltip: 'chat_live_vision'.tr,
                          iconColor: enabled ? AppColors.error : null,
                          onTap: vision.toggleLive,
                        ),
                      ],
                    );
                  }),
                  Obx(() {
                    final hasText = _c.inputText.value.trim().isNotEmpty;
                    if (!hasText ||
                        !Get.find<SettingsController>()
                            .showPolishPrompt
                            .value) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(left: Dt.composerToolGap),
                      child: AppCircleButton(
                        icon: LucideIcons.sparkles,
                        tooltip: 'chat_polish_prompt'.tr,
                        onTap: _c.polishPrompt,
                      ),
                    );
                  }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Right cluster: mic (muted circle) + primary CTA (solid dark)
                  // — fixed at the row end; tools scroll to its left.
                  Obx(() {
                    final loading = _c.isLoading.value || _c.isStreaming.value;
                    final hasContent = _c.inputText.value.isNotEmpty ||
                        _c.selectedFileName.value != null ||
                        _c.selectedImagePath.value != null ||
                        _c.selectedAttachments.isNotEmpty;
                    final micAvailable = _c.sttAvailable.value;
                    final voiceMode = _c.voiceMode.value;

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (loading) ...[
                          AppCircleButton(
                            icon: LucideIcons.square,
                            tooltip: 'chat_stop_generation'.tr,
                            onTap: _c.stopGenerating,
                            iconColor: AppColors.error,
                          ),
                          if (hasContent) ...[
                            const SizedBox(width: 8),
                            AppCtaButton(
                              icon: LucideIcons.arrowUp,
                              onTap: _c.sendMessage,
                            ),
                          ],
                        ] else ...[
                          if (!hasContent && micAvailable) ...[
                            AppCircleButton(
                              icon: LucideIcons.mic,
                              tooltip: voiceMode
                                  ? 'chat_hands_free_on'.tr
                                  : 'chat_voice_input'.tr,
                              iconColor: voiceMode
                                  ? Theme.of(context).primaryColor
                                  : (_c.isListening.value ? AppColors.error : null),
                              onTap: () {
                                if (_c.voiceMode.value) {
                                  _c.setVoiceMode(false);
                                } else {
                                  _c.toggleListening();
                                }
                              },
                              onLongPress: () {
                                if (!_c.voiceMode.value) {
                                  _c.setVoiceMode(true);
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                          AppCtaButton(
                            icon: LucideIcons.arrowUp,
                            onTap: hasContent ? _c.sendMessage : null,
                          ),
                        ],
                      ],
                    );
                  }),
                ]),
              ]),
            ),
          ],
        ),
      ),
    ),
  );
}
