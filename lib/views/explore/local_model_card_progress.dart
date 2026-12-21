part of 'local_model_card.dart';

Widget buildInlineDownloadProgress(BuildContext context, AiModel model) {
  final dp = _c.getDownloadProgress(model.filename)!;
  return Obx(() {
    final percent = dp.progress.value * 100;
    final totalLabel = dp.totalBytes.value > 0
        ? DownloadService.formatWholeMb(dp.totalBytes.value)
        : _c.modelSizeLabel(model);
    final remaining = dp.totalBytes.value <= 0
        ? 0
        : (dp.totalBytes.value - dp.downloadedBytes.value)
            .clamp(0, dp.totalBytes.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: dp.progress.value > 0 ? dp.progress.value : null,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
            color: AppColors.secondary,
            minHeight: 5,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: GoogleFonts.firaCode(
                fontSize: 13,
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  DownloadService.formatSpeed(dp.bytesPerSecond.value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(
                    fontSize: 12,
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Flexible(
              child: dp.isPaused.value
                  ? TextButton.icon(
                      onPressed: () => _c.resumeDownload(model.filename),
                      icon: const Icon(LucideIcons.play, size: 14),
                      label: const Text('Resume'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.success,
                        textStyle: const TextStyle(fontSize: 12),
                        iconSize: 14,
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )
                  : TextButton.icon(
                      onPressed: () => _c.pauseDownload(model.filename),
                      icon: const Icon(LucideIcons.pause, size: 14),
                      label: const Text('Pause'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.warning,
                        textStyle: const TextStyle(fontSize: 12),
                        iconSize: 14,
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: TextButton.icon(
                onPressed: () => _c.cancelDownload(model.filename),
                icon: const Icon(Icons.close, size: 14),
                label: Text('common_cancel'.tr),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                  textStyle: const TextStyle(fontSize: 12),
                  iconSize: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            Text(
              '${DownloadService.formatWholeMb(dp.downloadedBytes.value)} / $totalLabel',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor),
            ),
            if (dp.totalBytes.value > 0)
              Text(
                '${DownloadService.formatWholeMb(remaining)} left',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, color: Theme.of(context).hintColor),
              ),
            Text(
              'ETA: ${DownloadService.formatDuration(dp.eta)}',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor),
            ),
          ],
        ),
      ],
    );
  });
}

Widget buildErrorBox(BuildContext context, String error) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
    ),
    child: Text(
      error,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        color: AppColors.error,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}
