import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/chat_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../ffi/sd_ffi_bindings.dart';
import '../../services/inference_service.dart';
import '../../services/local_image_service.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/model_switcher_sheet.dart';
import 'chat_bars.dart';
import 'chat_dialogs.dart';

/// Chat app bar: session title, model/status line, drawer + overflow menu.
/// Extracted from views/chat_view.dart — behavior unchanged.

ChatController get _c => Get.find<ChatController>();

PreferredSizeWidget chatAppBar(BuildContext context, bool isDark) {
  final controller = _c;
  final canvasBg = isDark ? const Color(0xFF131314) : Colors.white;
  return AppBar(
    backgroundColor: canvasBg,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    elevation: 0,
    titleSpacing: 4,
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
          final backendName = backend.displayName.split(' ').first;
          model =
              '$backendName · ${localImage.loadedModelName.value.replaceAll('.gguf', '').replaceAll('.GGUF', '')}';
        } else {
          model = 'chat_no_model'.tr;
        }
      } else {
        model = settings.selectedCloudModelName;
        if (settings.cloudProvider.value == 'custom' && model.isNotEmpty) {
          model = '${settings.customCloudName.value}: $model';
        }
      }
      final statusColor = isLocal
          ? (isLocalReady ? AppColors.success : AppColors.warning)
          : const Color(0xFF4285F4);
      final title = sid.isEmpty
          ? 'CubicLM'
          : controller.sessions.firstWhereOrNull((s) => s.id == sid)?.title ??
              'Chat';
      return InkWell(
        onTap: () => showModelSwitcherSheet(context),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: appFont(
                  fontWeight: FontWeight.w600,
                  fontSize: 16.5,
                  letterSpacing: -0.3,
                  color: isDark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F),
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      model,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(
                        fontSize: 11.5,
                        color: isDark
                            ? const Color(0xFF9AA0A6)
                            : const Color(0xFF5F6368),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 14,
                    color: isDark
                        ? const Color(0xFF9AA0A6)
                        : const Color(0xFF5F6368),
                  ),
                ],
              ),
            ],
          ),
        ),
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
                    style: appFont(fontSize: 14)),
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
                    style: appFont(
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
                    style: appFont(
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
                    style: appFont(
                        fontSize: 14, color: hasSession ? null : muted)),
              ]),
            ),
          ],
        );
      }),
      Padding(
        padding: const EdgeInsets.only(right: 6),
        child: IconButton(
            tooltip: 'New Chat',
            icon: Icon(LucideIcons.edit,
                size: 19,
                color: isDark
                    ? const Color(0xFFE3E3E3)
                    : const Color(0xFF1F1F1F)),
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
