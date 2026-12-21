import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/model_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../models/ai_model.dart';
import '../../services/app_log_service.dart';
import '../../services/device_info_service.dart';
import '../../services/download_service.dart';
import '../../services/inference_service.dart';
import '../../services/local_image_service.dart';
import '../../theme/design_tokens.dart';
import 'provider_cards.dart';

part 'local_model_card_load.dart';
part 'local_model_card_progress.dart';

/// Local model card + download confirm + progress.
/// Extracted from views/model_view.dart.

ModelController get _c => Get.find<ModelController>();

/// Live fit dot from the same math as the load gate, so the card never
/// disagrees with what tapping Load does: green loads straight away,
/// amber warns first, red is refused (or asks first with the guard off).
/// Hidden while RAM/file size is unmeasurable.
Widget _ramFitDot(BuildContext context, AiModel model) {
  return Obx(() {
    // Read INSIDE the builder so this always subscribes: file sizes
    // arrive async after boot, and the old outside-read + early-return
    // fired the GetX empty-scope lint on every unmeasured card — plus
    // the dot now pops in live when the size lands.
    int fileBytes = 0;
    try {
      fileBytes = _c.fileSizes[model.filename] ?? 0;
    } catch (_) {}
    if (fileBytes <= 0) return const SizedBox.shrink();
    double availGb = 0;
    int kvBytes = 0;
    try {
      if (Get.isRegistered<DeviceInfoService>()) {
        final dev = Get.find<DeviceInfoService>();
        availGb = dev.availableRamGB.value;
        if (Get.isRegistered<SettingsController>()) {
          kvBytes = dev.estimatedKvBytes(
              Get.find<SettingsController>().effectiveContextSize);
        }
      }
    } catch (_) {}
    if (availGb <= 0) return const SizedBox.shrink();
    final fit = ModelController.ramFitFor(
      fileBytes: fileBytes,
      kvBytes: kvBytes,
      availableBytes: (availGb * 1024 * 1024 * 1024).round(),
    );
    final color = fit == RamFit.fits
        ? AppColors.success
        : fit == RamFit.tight
            ? AppColors.warning
            : AppColors.error;
    final label = fit == RamFit.fits
        ? 'Fits in RAM'
        : fit == RamFit.tight
            ? 'Tight fit'
            : 'No room';
    return Tooltip(
      message: fit == RamFit.fits
          ? 'Should load with current free RAM'
          : fit == RamFit.tight
              ? 'May warn about low memory before loading'
              : 'Blocked by the RAM guard — free memory or allow risky loads in Settings',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.firaCode(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  });
}






/// Device-tier (ranking) chip: LOW / MID / HIGH / ULTRA from RAM.
/// Service resolved outside Obx (see _ramFreeChip): no reactive source
/// while unregistered means no Obx at all, instead of an empty one.
Widget _tierChip(BuildContext context) {
  DeviceInfoService? dev;
  try {
    dev =
        Get.isRegistered<DeviceInfoService>() ? Get.find<DeviceInfoService>() : null;
  } catch (_) {}
  final d = dev;
  if (d == null) return const SizedBox.shrink();
  return Obx(() {
    final tier = d.deviceTier.value;
    if (tier.isEmpty) return const SizedBox.shrink();
    String desc = '';
    try {
      desc = d.tierDescription;
    } catch (_) {}
    // Neutral app-surface pill (no yellow wash) — matches the
    // dashboard tier label language.
    return Tooltip(
      message: desc.isEmpty ? '$tier-tier device' : desc,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color:
                  Theme.of(context).dividerColor.withValues(alpha: 0.6)),
        ),
        child: Text(
          '${tier.toUpperCase()} DEVICE',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 9,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  });
}



/// [index] is 0-based: when set (Dashboard list), a small serial
/// badge (1, 2, 3…) shows before the model name.
Widget buildModelCard(BuildContext context, AiModel model,
    {int? index}) {
  return Obx(() {
    final isDownloaded = _c.isDownloaded(model.filename);
    final inference = Get.find<InferenceService>();
    final localImage = Get.find<LocalImageService>();
    final isActive = inference.loadedModelName.value == model.filename ||
        localImage.loadedModelName.value == model.filename;
    final isCurrentlyDownloading = _c.isDownloadingModel(model.filename);
    final isAnyModelLoading =
        inference.isLoadingModel.value || localImage.isLoadingModel.value;
    final isThisTextModelLoading = inference.isLoadingModel.value &&
        inference.loadingModelName.value == model.filename;
    final isThisImageModelLoading = localImage.isLoadingModel.value &&
        localImage.loadedModelName.value == model.filename;
    final isThisModelLoading =
        isThisTextModelLoading || isThisImageModelLoading;
    final disableActions =
        _c.isImporting.value || isAnyModelLoading || isCurrentlyDownloading;

    DeviceInfoService? dev;
    try {
      if (Get.isRegistered<DeviceInfoService>()) {
        dev = Get.find<DeviceInfoService>();
      }
    } catch (_) {}

    final totalRam = dev?.totalRamGB.value ?? 0.0;
    final availRam = dev?.availableRamGB.value ?? 0.0;
    final usedRam = (totalRam - availRam).clamp(0.0, totalRam);
    final ramFrac = totalRam > 0 ? (usedRam / totalRam).clamp(0.0, 1.0) : 0.0;

    final res = _c.benchmarkFor(model.filename);
    final double? tps = (res?['tps'] as num?)?.toDouble();
    final dynamic ttftVal = res?['ttftMs'];
    final bool isBenchmarking = _c.benchmarking[model.filename] == true;

    final tierStr = dev?.deviceTier.value ?? 'ULTRA';
    final tierLabel = tierStr.isEmpty ? 'ULTRA' : tierStr.toUpperCase();

    String dateStr = '';
    if (res != null && res['at'] != null) {
      try {
        final dt = DateTime.parse(res['at'].toString()).toLocal();
        dateStr = '${dt.day}/${dt.month}/${dt.year}';
      } catch (_) {}
    }
    if (dateStr.isEmpty) {
      final now = DateTime.now();
      dateStr = '${now.day}/${now.month}/${now.year}';
    }

    final lastLoadModel = dev?.lastLoadModelName.value ?? '';
    final beforeGb = dev?.ramBeforeLoadGb.value ?? 0.0;
    final afterGb = dev?.ramAfterLoadGb.value ?? 0.0;
    final usedByModel = (beforeGb - afterGb).clamp(0.0, beforeGb);

    final showIndexBadge = index != null || isActive;
    final displayIndex = (index ?? 0) + 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive
              ? (Get.isRegistered<SettingsController>() &&
                      Get.find<SettingsController>().isBoldTheme.value
                  ? Colors.white
                  : AppColors.success.withValues(alpha: 0.5))
              : Theme.of(context).dividerColor.withValues(alpha: 0.2),
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top Header Row ──
            Row(
              children: [
                if (showIndexBadge)
                  Container(
                    width: 28,
                    height: 28,
                    margin: const EdgeInsets.only(right: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$displayIndex',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Dt.accent,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    model.name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    softWrap: true,
                  ),
                ),
                if (isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'ACTIVE',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!isActive &&
                    _c.bestBenchmarkedFilename() == model.filename)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '⚡ BEST ON DEVICE',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Dt.accent,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Model Description ──
            Text(
              model.description.isNotEmpty
                  ? model.description
                  : '${model.name} quantized model for efficient on-device inference.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),

            // ── Box 1: Size, RAM Fit, Device Tier ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.hardDrive,
                      size: 15,
                      color:
                          Theme.of(context).hintColor.withValues(alpha: 0.7)),
                  const SizedBox(width: 6),
                  Text(
                    _c.modelSizeLabel(model),
                    style: GoogleFonts.firaCode(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '|',
                    style: TextStyle(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _ramFitDot(context, model),
                  const Spacer(),
                  _tierChip(context),
                ],
              ),
            ),

            // ── Box 2: RAM Progress Circle & Performance Metrics ──
            if (isDownloaded || isActive) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    // Left: RAM Circle Arc & Status
                    Row(
                      children: [
                        SizedBox(
                          width: 52,
                          height: 52,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 52,
                                height: 52,
                                child: CircularProgressIndicator(
                                  value: ramFrac,
                                  strokeWidth: 5,
                                  backgroundColor: Theme.of(context)
                                      .dividerColor
                                      .withValues(alpha: 0.25),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    availRam >= 3.0
                                        ? AppColors.success
                                        : availRam >= 1.5
                                            ? AppColors.warning
                                            : AppColors.error,
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    usedRam > 0
                                        ? usedRam.toStringAsFixed(1)
                                        : '—',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                  ),
                                  Text(
                                    'GB',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(context).hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'RAM',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).hintColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              availRam > 0
                                  ? '${availRam.toStringAsFixed(1)} GB free'
                                  : 'RAM unknown',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Right: Speed, TTFT & Benchmark action
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.zap,
                                size: 14, color: Dt.accent),
                            const SizedBox(width: 6),
                            Text(
                              tps != null
                                  ? '${tps.toStringAsFixed(1)} tok/s'
                                  : '— tok/s',
                              style: GoogleFonts.firaCode(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.timer,
                                size: 14,
                                color: Theme.of(context)
                                    .hintColor
                                    .withValues(alpha: 0.7)),
                            const SizedBox(width: 6),
                            Text(
                              ttftVal != null
                                  ? 'TTFT ${ttftVal}ms'
                                  : 'TTFT —',
                              style: GoogleFonts.firaCode(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).hintColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: (disableActions ||
                                  isBenchmarking ||
                                  !_c.canLoadLocal)
                              ? null
                              : () => _c.runBenchmark(model.filename),
                          borderRadius: BorderRadius.circular(6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isBenchmarking)
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              else
                                Icon(LucideIcons.info,
                                    size: 13,
                                    color: Theme.of(context).primaryColor),
                              const SizedBox(width: 4),
                              Text(
                                isBenchmarking
                                    ? 'Benchmarking…'
                                    : 'Benchmark',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ── Box 3: Hardware & Memory Impact Details ──
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This device • $tierLabel device • $dateStr',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: Theme.of(context).hintColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(LucideIcons.memoryStick,
                            size: 14, color: Theme.of(context).hintColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            (lastLoadModel == model.filename &&
                                    beforeGb > 0 &&
                                    afterGb > 0)
                                ? 'Loaded: used ~${usedByModel.toStringAsFixed(1)} GB (${beforeGb.toStringAsFixed(1)} -> ${afterGb.toStringAsFixed(1)} GB free)'
                                : (availRam > 0
                                    ? 'Loaded: RAM impact not recorded for this model'
                                    : 'Loaded: RAM unknown'),
                            style: GoogleFonts.firaCode(
                              fontSize: 11,
                              color: Theme.of(context).hintColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // ── Quant Variant Selection Chips (if not downloaded) ──
            if (model.variants.isNotEmpty &&
                !isDownloaded &&
                !isCurrentlyDownloading) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final opt in model.variantOptions())
                    ChoiceChip(
                      label: Text(
                        opt.filename == model.filename
                            ? 'Default'
                            : (model.variants
                                .firstWhere(
                                  (v) => v.filename == opt.filename,
                                  orElse: () => ModelVariant(
                                      quant: opt.filename,
                                      filename: opt.filename,
                                      url: opt.url),
                                )
                                .quant),
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      selected: _c.resolveForDownload(model).filename ==
                          opt.filename,
                      selectedColor: Dt.accent.withValues(alpha: 0.2),
                      onSelected: (_) =>
                          _c.selectVariant(model, opt.filename),
                    ),
                ],
              ),
            ],

            // ── Bottom Action Row: Load / Unload / Download + Delete ──
            if (!isCurrentlyDownloading) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: isActive
                        ? OutlinedButton(
                            onPressed:
                                disableActions ? null : () => _c.unloadModel(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.onSurface,
                              side: BorderSide(
                                color: Theme.of(context)
                                    .dividerColor
                                    .withValues(alpha: 0.8),
                              ),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: GoogleFonts.plusJakartaSans(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Unload'),
                          )
                        : isDownloaded
                            ? Tooltip(
                                message: _c.canLoadLocal
                                    ? 'Load model'
                                    : 'On-device models are not supported on this platform — use Cloud mode',
                                child: FilledButton(
                                  onPressed:
                                      (disableActions || !_c.canLoadLocal)
                                          ? null
                                          : () => _guardedLoad(model.filename),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Dt.accent,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    textStyle: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  child: const Text('Load'),
                                ),
                              )
                            : FilledButton.icon(
                                onPressed: disableActions
                                    ? null
                                    : () => confirmDownload(context, model),
                                icon: const Icon(LucideIcons.download, size: 18),
                                label: const Text('Download'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Dt.accent,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  textStyle: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                  ),
                  if (isDownloaded) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: disableActions
                          ? null
                          : () =>
                              confirmDeleteModel(context, model.filename),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          LucideIcons.trash2,
                          size: 20,
                          color: AppColors.error.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],

            // ── Download or Model Load Progress ──
            if (isCurrentlyDownloading) ...[
              const SizedBox(height: 16),
              buildInlineDownloadProgress(context, model),
            ],
            if (isThisModelLoading) ...[
              const SizedBox(height: 16),
              buildModelLoadingProgress(context, model),
            ],
          ],
        ),
      ),
    );
  });
}

