part of 'local_model_card.dart';

/// Load guarded end-to-end: any Dart-side throw (even before the first
/// await) becomes a persisted log row + snackbar instead of a silent
/// zone error. Native kills are covered by the load breadcrumb.
Future<void> _guardedLoad(String filename) async {  try {
    await _c.loadModel(filename);
  } catch (e) {
    try {
      Get.find<AppLogService>().error(
        'Model load threw: $filename',
        details: '$e',
        category: LogCategory.model,
      );
    } catch (_) {}
    Get.snackbar(
      'Load failed',
      '$e',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 6),
    );
  }
}

void confirmDownload(BuildContext context, AiModel model,
    {bool isToDownloadsFolder = false}) {
  // Honor the card's quant pick: everything below stays filename-keyed.
  model = _c.resolveForDownload(model);
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(
            isToDownloadsFolder
                ? Icons.save_alt
                : Icons.cloud_download_outlined,
            color: Dt.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isToDownloadsFolder
                  ? 'model_save_to_downloads'.tr
                  : 'model_download_title'.tr,
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isToDownloadsFolder
                ? 'You are about to save ${model.name} to ${_c.saveToDownloadsLabel}.'
                : 'You are about to download ${model.name} for use in the app.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sd_storage_outlined, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Size: ${_c.modelSizeLabel(model)}',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FutureBuilder<String>(
            future: Get.isRegistered<DownloadService>()
                ? Get.find<DownloadService>().modelsDir
                : Future.value(''),
            builder: (ctx2, snap) {
              final full = snap.data ?? '';
              if (full.isEmpty) return const SizedBox.shrink();
              // Shorten the app-private prefix; full path on copy.
              final short = full.replaceFirst(
                  RegExp(r'^/data/(user/\d+/|data/)com\.cubiclm\.app/'),
                  'app-private/');
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(ctx2)
                      .colorScheme
                      .surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.folder_outlined, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            short,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.firaCode(fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'App-private — Android lets AI runtimes live only here.',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                color: Theme.of(ctx2).hintColor),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy full path',
                      icon: const Icon(Icons.copy, size: 16),
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: full));
                        Get.snackbar('Copied', 'Model folder path copied.',
                            snackPosition: SnackPosition.BOTTOM,
                            duration: const Duration(seconds: 2));
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.wifi, color: AppColors.warning, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'model_wifi_warning'.tr,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          // ── Platforms with no local runtime at all (Web): set
          // expectations before the user downloads gigabytes they
          // cannot load. Windows serves GGUF via the local server. ──
          if (!_c.canLoadLocal) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Dt.accent.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.cloud, color: Dt.accent, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'On-device loading is not supported on this platform. On this device, chat with models via Cloud mode.',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          child: Text('common_cancel'.tr,
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700, color: Theme.of(ctx).hintColor)),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            if (isToDownloadsFolder) {
              _c.downloadModelToDownloads(model);
            } else {
              _c.downloadModel(model);
            }
          },
          style: FilledButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          child: Text(
              isToDownloadsFolder
                  ? 'model_save_now'.tr
                  : 'model_download_now'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    ),
  );
}


