import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/chat_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../ffi/sd_ffi_bindings.dart';
import '../../services/inference_service.dart';
import '../../services/local_image_service.dart';
import '../../theme/design_tokens.dart';
import 'chat_bars.dart';
import 'chat_dialogs.dart';

/// Chat app bar: session title, model/status line, drawer + overflow menu.
/// Extracted from views/chat_view.dart — behavior unchanged.

ChatController get _c => Get.find<ChatController>();

PreferredSizeWidget chatAppBar(BuildContext context, bool isDark) {
  final controller = _c;
  return AppBar(
    backgroundColor:
        Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.8),
    flexibleSpace: ClipRRect(
      child: Obx(() => BackdropFilter(
            filter: ImageFilter.blur(
                sigmaX: AppColors.blurSigma, sigmaY: AppColors.blurSigma),
            child: Container(color: Colors.transparent),
          )),
    ),
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    titleSpacing: 0,
    title: Obx(() {
      final sid = controller.currentSessionId.value;
      final settings = Get.find<SettingsController>();
      final inf = Get.find<InferenceService>();
      final isLocal = settings.inferenceMode.value == 'local';
      final localImage = Get.find<LocalImageService>();
      final isLocalReady =
          inf.isModelLoaded.value || localImage.isModelLoaded.value;
      String model;
      if (isLocal) {
        if (inf.isModelLoaded.value) {
          model = inf.loadedModelName.value
              .replaceAll('.gguf', '')
              .replaceAll('.GGUF', '');
        } else if (localImage.isModelLoaded.value) {
          final backend = localImage.currentBackend.value;
          final backendEmoji = backend == Backend.cpu ? '🖥' : '⚡';
          final backendName = backend.displayName.split(' ').first;
          model =
              '$backendEmoji $backendName · ${localImage.loadedModelName.value.replaceAll('.gguf', '').replaceAll('.GGUF', '')}';
        } else {
          model = 'chat_no_model'.tr;
        }
        // Layout ellipsis handles truncation — no hard substring cut.
      } else {
        model = settings.selectedCloudModelName;
        if (settings.cloudProvider.value == 'custom' && model.isNotEmpty) {
          model = '${settings.customCloudName.value}: $model';
        }
      }
      final statusColor = isLocal
          ? (isLocalReady ? AppColors.success : AppColors.warning)
          : Theme.of(context).primaryColor;
      final title = sid.isEmpty
          ? 'CubicLM'
          : controller.sessions.firstWhereOrNull((s) => s.id == sid)?.title ??
              'Chat';
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  letterSpacing: -0.5,
                  color: isDark ? AppColors.textPrimary : Dt.textPrimary),
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Row(children: [
            Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.4),
                        blurRadius: 4,
                      )
                    ],
                    color: statusColor)),
            const SizedBox(width: 6),
            Expanded(
                child: Text(
                    '$model · ${isLocal ? 'chat_local'.tr : 'chat_cloud'.tr}',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                        fontWeight: FontWeight.w600))),
          ]),
        ]),
      );
    }),
    leading: Builder(
      builder: (ctx) => IconButton(
        icon: Icon(LucideIcons.menu,
            size: Dt.iconSize - 2,
            color: isDark ? AppColors.textPrimary : Dt.iconDefault),
        onPressed: () => Scaffold.of(ctx).openDrawer(),
      ),
    ),
    actions: [
      contextRingButton(context, isDark),
      notificationBell(context, isDark),
      Obx(() {
        final hasSession = controller.currentSessionId.value.isNotEmpty;
        final selecting = controller.selectionMode.value;
        final iconColor = isDark ? AppColors.textPrimary : Dt.iconDefault;
        final muted = Theme.of(context).hintColor;
        return PopupMenuButton<String>(
          tooltip: 'More options',
          icon: Icon(LucideIcons.moreVertical,
              size: Dt.iconSize - 2, color: iconColor),
          onSelected: (v) {
            if (v == 'find') controller.toggleFind(true);
            if (v == 'export') _exportCurrentSession(context, controller);
            if (v == 'select') controller.toggleSelectionMode();
            if (v == 'arena') controller.toggleResponseMode();
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'arena',
              child: Row(children: [
                Icon(LucideIcons.gitCompare,
                    size: 16,
                    color: controller.responseMode.value > 0
                        ? Theme.of(context).primaryColor
                        : null),
                const SizedBox(width: 10),
                Text(
                    controller.responseMode.value == 0
                        ? 'Compare Mode: OFF'
                        : (controller.responseMode.value == 1
                            ? 'Dual Mode'
                            : 'Triple Mode'),
                    style: GoogleFonts.plusJakartaSans(fontSize: 14)),
              ]),
            ),
            PopupMenuItem(
              value: 'find',
              enabled: hasSession,
              child: Row(children: [
                Icon(LucideIcons.search,
                    size: 16, color: hasSession ? null : muted),
                const SizedBox(width: 10),
                Text('Find in chat',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: hasSession ? null : muted)),
              ]),
            ),
            PopupMenuItem(
              value: 'export',
              enabled: hasSession,
              child: Row(children: [
                Icon(LucideIcons.share2,
                    size: 16, color: hasSession ? null : muted),
                const SizedBox(width: 10),
                Text('Export chat',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: hasSession ? null : muted)),
              ]),
            ),
            PopupMenuItem(
              value: 'select',
              enabled: hasSession,
              child: Row(children: [
                Icon(
                    selecting
                        ? LucideIcons.checkSquare
                        : LucideIcons.listChecks,
                    size: 16,
                    color: selecting
                        ? Theme.of(context).primaryColor
                        : (hasSession ? null : muted)),
                const SizedBox(width: 10),
                Text(selecting ? 'Done selecting' : 'Select messages',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: hasSession ? null : muted)),
              ]),
            ),
          ],
        );
      }),
      Padding(
        padding: const EdgeInsets.only(right: 12),
        child: IconButton(
            tooltip: 'New Chat',
            icon: Icon(LucideIcons.messageSquarePlus,
                size: Dt.iconSize - 2,
                color: isDark
                    ? Theme.of(context).primaryColor
                    : Theme.of(context).primaryColor),
            onPressed: () => controller.createNewChat()),
      ),
    ],
  );
}

Future<void> _exportCurrentSession(
    BuildContext context, ChatController controller) async {
  final sid = controller.currentSessionId.value;
  if (sid.isEmpty) return;
  final session = controller.sessions.firstWhereOrNull((s) => s.id == sid);
  if (session == null) return;
  await exportSession(context, session);
}
