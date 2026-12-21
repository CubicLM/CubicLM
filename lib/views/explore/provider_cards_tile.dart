part of 'provider_cards.dart';

Widget modelListTile(
  BuildContext context,
  CloudModelController cloud,
  String providerId, {
  required int index,
  required String model,
  required bool isActive,
  required bool isFree,
  required bool isDark,
  ModelHealthStatus healthStatus = ModelHealthStatus.unknown,
  String healthError = '',
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: isActive ? Dt.accent.withValues(alpha: 0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: isActive
                  ? Dt.accent.withValues(alpha: 0.15)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${index + 1}',
              style: GoogleFonts.firaCode(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isActive ? Dt.accent : Theme.of(context).hintColor,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? Dt.accent : Colors.transparent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Obx(() {
              final isEnabled = cloud.isModelEnabled(providerId, model);
              return Text(
                model,
                style: GoogleFonts.firaCode(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isEnabled
                      ? (isActive
                          ? Dt.accent
                          : (isDark ? Colors.white70 : Colors.black87))
                      : Theme.of(context).hintColor.withValues(alpha: 0.4),
                  decoration: isEnabled ? null : TextDecoration.lineThrough,
                ),
                overflow: TextOverflow.ellipsis,
              );
            }),
          ),
          const SizedBox(width: 6),
          Obx(() {
            final isEnabled = cloud.isModelEnabled(providerId, model);
            return IconButton(
              icon: Icon(
                isEnabled ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 16,
                color: isEnabled
                    ? Dt.accent
                    : Theme.of(context).hintColor.withValues(alpha: 0.5),
              ),
              tooltip: isEnabled
                  ? 'Enabled in global switcher (tap to hide)'
                  : 'Disabled in global switcher (tap to show)',
              onPressed: () => cloud.toggleModelEnabled(providerId, model),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(4),
            );
          }),
          const SizedBox(width: 4),
          Obx(() {
            final isFav = cloud.isFavorite(providerId, model);
            return IconButton(
              icon: Icon(
                isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 16,
                color: isFav ? Colors.amber : Theme.of(context).hintColor.withValues(alpha: 0.5),
              ),
              tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
              onPressed: () => cloud.toggleFavorite(providerId, model),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(4),
            );
          }),
          if (healthStatus == ModelHealthStatus.online ||
              healthStatus == ModelHealthStatus.failed ||
              healthStatus == ModelHealthStatus.testing) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: healthStatus == ModelHealthStatus.online
                  ? 'Online — answered a test call'
                  : healthStatus == ModelHealthStatus.testing
                      ? 'Testing…'
                      : (healthError.isEmpty
                          ? 'Failed'
                          : 'Failed: $healthError'),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: healthStatus == ModelHealthStatus.online
                      ? AppColors.success
                      : healthStatus == ModelHealthStatus.testing
                          ? Dt.accent
                          : AppColors.error,
                ),
              ),
            ),
          ],
          if (isFree) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text('FREE',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: AppColors.success)),
            ),
          ],
          if (isActive) ...[
            const SizedBox(width: 8),
            const Icon(LucideIcons.checkCircle, size: 16, color: Dt.accent),
          ],
        ],
      ),
    ),
  );
}

Widget buildModelLoadingProgress(BuildContext context, AiModel model) {
  final inference = Get.find<InferenceService>();
  return Obx(() {
    final progress = inference.modelLoadProgress.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'model_initializing'.tr,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Dt.accent,
              ),
            ),
            Text(
              '${(progress * 100).toStringAsFixed(0)}%',
              style: GoogleFonts.firaCode(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Dt.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress > 0 ? progress : null,
            backgroundColor: Dt.accent.withValues(alpha: 0.1),
            color: Dt.accent,
            minHeight: 4,
          ),
        ),
      ],
    );
  });
}

Future<void> confirmDeleteModel(BuildContext context, String filename) async {
  final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('model_delete_title'.tr,
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
          content: Text('model_delete_desc'.tr,
              style: GoogleFonts.plusJakartaSans(fontSize: 14)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('common_cancel'.tr),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('common_delete'.tr),
            ),
          ],
        ),
      ) ??
      false;
  if (confirmed) await _c.deleteModel(filename);
}
