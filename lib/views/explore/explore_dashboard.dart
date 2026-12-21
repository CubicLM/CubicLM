/// Explore → Dashboard scope: greeting, full Active Intelligence (rings,
/// RAM zone, chip advice — everything the old standalone card had),
/// downloaded-models framed box with search, usage stats, shortcuts.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/chat_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/model_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../core/routes.dart';
import '../../models/ai_model.dart';
import '../../services/chip_advice.dart';
import '../../services/device_info_service.dart';
import '../../services/inference_service.dart';
import '../../services/power_info_service.dart';
import '../../services/soc_family.dart';
import '../../services/storage_info_service.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/soc_brand_icon.dart';
import '../context_window_view.dart';
import '../hub/hub_widgets.dart';
import '../device_info_view.dart';
import 'add_model_sheet.dart';
import 'local_model_card.dart';

part 'explore_downloaded.dart';
part 'explore_rings.dart';
part 'explore_tile.dart';
part 'explore_active.dart';
part 'explore_features.dart';

/// Dashboard page content hosted inside Explore (ModelView).
class ExploreDashboard extends StatefulWidget {
  const ExploreDashboard({super.key});

  @override
  State<ExploreDashboard> createState() => _ExploreDashboardState();
}

class _ExploreDashboardState extends State<ExploreDashboard> {
  Timer? _retryTimer;
  int _retries = 0;

  @override
  void initState() {
    super.initState();
    // Self-heal: if DeviceInfoService wasn't registered on the first
    // build, the Obx below tracked nothing from it — RAM would sit at
    // zeros forever (until some unrelated rebuild). Retry a few times
    // so RAM info always appears on its own.
    _retryTimer =
        Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      double total = 0;
      try {
        if (Get.isRegistered<DeviceInfoService>()) {
          total = Get.find<DeviceInfoService>().totalRamGB.value;
        }
      } catch (_) {}
      _retries++;
      if (total > 0 || _retries >= 4) {
        _retryTimer?.cancel();
        _retryTimer = null;
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  HomeController? get _home {
    try {
      return Get.find<HomeController>();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // ── Reactive inputs up front ──
      ProfileController? profile;
      InferenceService? inference;
      DeviceInfoService? dev;
      ChatController? chat;
      ModelController? models;
      try {
        profile = Get.find<ProfileController>();
      } catch (_) {}
      try {
        inference = Get.find<InferenceService>();
      } catch (_) {}
      try {
        dev = Get.find<DeviceInfoService>();
      } catch (_) {}
      try {
        chat = Get.find<ChatController>();
      } catch (_) {}
      try {
        models = Get.find<ModelController>();
      } catch (_) {}

      final greeting = profile?.greetingNow() ?? 'Hello';
      final modelLoaded = inference?.isModelLoaded.value ?? false;
      final modelName = inference?.loadedModelName.value ?? '';
      final gpu = inference?.isGpuAccelerated.value ?? false;
      final gpuName = inference?.gpuName.value ?? '';
      final ctxUsed = inference?.contextTokensUsed.value ?? 0;
      final ctxTotal = inference?.contextTokensTotal.value ?? 0;
      final totalRam = dev?.totalRamGB.value ?? 0.0;
      final availRam = dev?.availableRamGB.value ?? 0.0;
      final chatCount = chat?.sessions.length ?? 0;
      final modelCount = models?.downloadedCount ?? 0;
      double? tps;
      try {
        final res = models?.benchmarkFor(modelName);
        tps = (res?['tps'] as num?)?.toDouble();
      } catch (_) {}
      final advice = adviseChip(
        family: dev?.socFamily.value ?? SocFamily.unknown,
        processorName: dev?.processorName.value ?? '',
        socHardware: dev?.socHardware.value ?? '',
        totalRamGb: totalRam,
      );
      final backend = gpu ? 'GPU · $gpuName' : 'CPU Neural Engine';
      final tier = dev?.deviceTier.value ?? '';
      final tierLabel =
          tier.isEmpty ? '' : '${tier[0].toUpperCase()}${tier.substring(1)}';
      final roomMb = ((availRam - 0.25) / 1.25 * 1024).round();
      String? quant;
      try {
        quant = Get.find<SettingsController>().recommendedQuantization;
      } catch (_) {}
      String? best;
      try {
        best = models?.bestBenchmarkedFilename();
      } catch (_) {}
      // Last load impact (before → after free RAM). Rx: tracked below.
      String snapName = '';
      double snapBefore = 0;
      double snapAfter = 0;
      try {
        snapName = dev?.lastLoadModelName.value ?? '';
        snapBefore = dev?.ramBeforeLoadGb.value ?? 0;
        snapAfter = dev?.ramAfterLoadGb.value ?? 0;
      } catch (_) {}
      final showImpact = modelLoaded &&
          snapAfter > 0 &&
          snapBefore > 0 &&
          (snapName.isEmpty || snapName == modelName);
      final impactDelta = snapBefore - snapAfter;

      final ramFrac =
          totalRam > 0 ? ((totalRam - availRam) / totalRam).clamp(0.0, 1.0) : 0.0;
      final ctxFrac =
          ctxTotal > 0 ? (ctxUsed / ctxTotal).clamp(0.0, 1.0) : 0.0;

      // No own ListView: this renders inline inside ModelView's outer
      // ListView (nested scrollables break). Only the downloaded frame
      // below owns a fixed-height inner scroll.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(greeting,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(_todayLine(),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).hintColor)),
          const SizedBox(height: 16),
          const HubSectionTitle('Active Intelligence'),
          // Always show the Active Intelligence card — loaded or not.
          // (b9790ff swapped it for buildModelCard once a model loaded,
          // which hid the rings/RAM-status/chip-advice widget entirely.
          // _activeCard already renders the loaded state: model name,
          // backend · ctx · tok/s, live rings and load impact. The same
          // model card with Benchmark/Delete/Unload still lives in the
          // Downloaded Models frame below, and _activeCard carries its
          // own Unload action when loaded.)
          _activeCard(context,
              loaded: modelLoaded,
              name: modelName,
              backend: backend,
              ctxUsed: ctxUsed,
              ctxTotal: ctxTotal,
              tps: tps,
              ramFrac: ramFrac,
              ctxFrac: ctxFrac,
              availRam: availRam,
              totalRam: totalRam,
              tierLabel: tierLabel,
              roomMb: roomMb,
              quant: quant,
              best: best,
              advice: advice,
              socFam: dev?.socFamily.value ?? SocFamily.unknown,
              showImpact: showImpact,
              snapBefore: snapBefore,
              snapAfter: snapAfter,
              impactDelta: impactDelta,
              isLoading: inference?.isLoadingModel.value ?? false,
              onUnload: models == null
                  ? null
                  : () {
                      models?.unloadModel();
                    },
              onRefresh: () {
                try {
                  dev?.refreshMemoryInfo();
                } catch (_) {}
              }),
          const SizedBox(height: 20),
          const HubSectionTitle('Downloaded Models'),
          const _DownloadedFrame(),
          const SizedBox(height: 20),
          const HubSectionTitle('Usage'),
          Row(children: [
            Expanded(
                child: HubStatTile(
                    value: '$chatCount',
                    caption: 'Chats',
                    icon: LucideIcons.messageSquare)),
            const SizedBox(width: 10),
            Expanded(
                child: HubStatTile(
                    value: '$modelCount',
                    caption: 'Models on device',
                    icon: LucideIcons.download)),
            const SizedBox(width: 10),
            Expanded(
                child: InkWell(
                    onTap: () =>
                        Get.to(() => const ContextWindowView()),
                    borderRadius: BorderRadius.circular(16),
                    child: HubStatTile(
                        value: ctxTotal > 0 ? '$ctxTotal' : '—',
                        caption: 'Context window',
                        icon: LucideIcons.brainCircuit))),
          ]),
          const SizedBox(height: 20),
          const HubSectionTitle('Features'),
          _featureGrid(context, chatCount, modelCount),
          const SizedBox(height: 16),
        ],
      );
    });
  }

  /// "Wednesday, 24 September" — hand-rolled (no intl dependency).
  String _todayLine() {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }
}
