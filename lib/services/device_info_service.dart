import 'package:flutter/foundation.dart' show debugPrint;
import 'package:get/get.dart';

import 'device_info_native.dart' if (dart.library.html) 'device_info_web.dart'
    as platform_info;
import 'gguf_kv_estimate.dart';
import 'soc_family.dart';

/// Device capability detection — reads RAM to set safe inference limits.
/// Cross-platform: works on Android/iOS natively, defaults on web.
class DeviceInfoService extends GetxService {
  final totalRamGB = 0.0.obs;
  final availableRamGB = 0.0.obs;
  final deviceTier = ''.obs; // 'low', 'mid', 'high', 'ultra'
  final isTensorSoC = false.obs;
  final socFamily = SocFamily.unknown.obs;
  final socHardware = ''.obs;
  final processorName = ''.obs;
  final gpuName = ''.obs;

  // Device specification for the spec card.
  final deviceLabel = ''.obs; // e.g. "Xiaomi Redmi K20 Pro"
  final osVersion = ''.obs; // e.g. "Android 11 · SDK 30"
  final cpuInfo = ''.obs; // e.g. "8 cores · arm64-v8a"
  /// Raw core count behind [cpuInfo] (0 = unknown). Drives
  /// thread auto-tuning: [SettingsController.recommendedThreads].
  final cpuCores = 0.obs;

  // Last model-load RAM impact (before → after free RAM), for the
  // Dashboard's "what did this model cost me" line. Recorded by the
  // load facade around every successful load; cleared on unload.
  final lastLoadModelName = ''.obs;
  final ramBeforeLoadGb = 0.0.obs;
  final ramAfterLoadGb = 0.0.obs;

  /// Snapshot free RAM before a load starts (pure Rx, test-safe).
  void snapshotBeforeLoad(String modelName) {
    try {
      lastLoadModelName.value = modelName;
      ramBeforeLoadGb.value = availableRamGB.value;
      ramAfterLoadGb.value = 0;
    } catch (_) {}
  }

  /// Re-read RAM after a load finished and snapshot it.
  Future<void> snapshotAfterLoad() async {
    try {
      await refreshMemoryInfo();
    } catch (_) {}
    try {
      ramAfterLoadGb.value = availableRamGB.value;
    } catch (_) {}
  }

  /// Drop the snapshot (unload frees the RAM again).
  void clearLoadSnapshot() {
    try {
      lastLoadModelName.value = '';
      ramBeforeLoadGb.value = 0;
      ramAfterLoadGb.value = 0;
    } catch (_) {}
  }

  /// Re-read everything (available RAM drifts; cheap enough on demand).
  Future<void> refresh() => refreshMemoryInfo();

  // Recommended limits based on device RAM
  int get recommendedContextSize => _tierConfig['contextSize']!;
  int get recommendedMaxTokens => _tierConfig['maxTokens']!;
  int get maxSafeContextSize => _tierConfig['maxContextSize']!;
  int get maxSafeTokens => _tierConfig['maxSafeTokens']!;

  Map<String, int> get _tierConfig {
    final ram = totalRamGB.value;
    if (ram <= 4) {
      return {
        'contextSize': 1024,
        'maxTokens': 256,
        'maxContextSize': 2048,
        'maxSafeTokens': 512,
      };
    } else if (ram <= 6) {
      return {
        'contextSize': 2048,
        'maxTokens': 512,
        'maxContextSize': 4096,
        'maxSafeTokens': 1024,
      };
    } else if (ram <= 8) {
      return {
        'contextSize': 4096,
        'maxTokens': 1024,
        'maxContextSize': 8192,
        'maxSafeTokens': 2048,
      };
    } else if (ram <= 12) {
      return {
        'contextSize': 4096,
        'maxTokens': 2048,
        'maxContextSize': 8192,
        'maxSafeTokens': 4096,
      };
    } else {
      return {
        'contextSize': 8192,
        'maxTokens': 4096,
        'maxContextSize': 16384,
        'maxSafeTokens': 4096,
      };
    }
  }

  Future<DeviceInfoService> init() async {
    await refreshMemoryInfo();

    // Classify device tier
    final ram = totalRamGB.value;
    if (ram <= 4) {
      deviceTier.value = 'low';
    } else if (ram <= 6) {
      deviceTier.value = 'mid';
    } else if (ram <= 8) {
      deviceTier.value = 'high';
    } else {
      deviceTier.value = 'ultra';
    }

    debugPrint('[DeviceInfo] RAM: ${totalRamGB.value.toStringAsFixed(1)}GB total, '
        '${availableRamGB.value.toStringAsFixed(1)}GB available, '
        'tier: ${deviceTier.value}, tensor: ${isTensorSoC.value}, '
        'soc: ${socFamily.value.name}, hw: ${socHardware.value}, '
        'proc: ${processorName.value}');
    return this;
  }

  Future<void> refreshMemoryInfo() async {
    final info = await platform_info.getDeviceInfo();
    // Never overwrite good readings with transient zeros: a hiccup in
    // the native probe must not zero out RAM state (it hides the RAM
    // card and, worse, poisons the load gate + eviction decisions).
    //
    // Assign-only-if-changed: this runs on the 2s sampling tick and a
    // bare `.value =` notifies every subscriber even when nothing
    // moved — that rebuilt every mounted tab twice a second and made
    // the whole page feel laggy. Free RAM still ticks (it genuinely
    // moves); everything else goes quiet.
    final total = (info['totalRamGB'] as num?)?.toDouble() ?? 0;
    if (total > 0 && total != totalRamGB.value) {
      totalRamGB.value = total;
    }
    final avail = (info['availableRamGB'] as num?)?.toDouble() ?? -1;
    if (avail > 0 && avail != availableRamGB.value) {
      availableRamGB.value = avail;
    }
    final tensor = (info['isTensorSoC'] as num? ?? 0.0) > 0.5;
    if (tensor != isTensorSoC.value) isTensorSoC.value = tensor;
    // Native exchanges the family as an index; Dart-side families past
    // index 8 (amd/intel, set by desktop vendor detection) round-trip
    // through the same map — clamp to the enum length, not to 8, or
    // every refresh resets them to unknown (logo + advice flicker).
    final rawIndex = (info['socFamily'] as num? ?? 8).toInt();
    final maxIndex = SocFamily.values.length - 1;
    final clamped = rawIndex < 0 ? 0 : (rawIndex > maxIndex ? 8 : rawIndex);
    final fam = SocFamily.values[clamped];
    if (fam != socFamily.value) socFamily.value = fam;
    final hw = (info['socHardware'] as String?) ?? '';
    if (hw != socHardware.value) socHardware.value = hw;
    final proc = (info['processor'] as String?) ?? '';
    if (proc != processorName.value) processorName.value = proc;
    final gpu = (info['gpuName'] as String?) ?? '';
    if (gpu != gpuName.value) gpuName.value = gpu;
    final brand = (info['deviceBrand'] as String?) ?? '';
    final model = (info['deviceModel'] as String?) ?? '';
    final label = '$brand $model'.trim();
    if (label != deviceLabel.value) deviceLabel.value = label;
    final osv = (info['osVersion'] as String?) ?? '';
    if (osv != osVersion.value) osVersion.value = osv;
    final cores = (info['cpuCores'] as num?)?.toInt() ?? 0;
    if (cores > 0 && cores != cpuCores.value) cpuCores.value = cores;
    final abi = (info['cpuAbi'] as String?) ?? '';
    final ci = [
      if (cores > 0) '$cores cores',
      if (abi.isNotEmpty) abi,
    ].join(' · ');
    if (ci != cpuInfo.value) cpuInfo.value = ci;
  }

  String get tierDescription {
    switch (deviceTier.value) {
      case 'low':
        return '⚠️ Low RAM (${totalRamGB.value.toStringAsFixed(1)}GB) — Use small models only';
      case 'mid':
        return '📱 Mid-range (${totalRamGB.value.toStringAsFixed(1)}GB) — Good for 1-3B models';
      case 'high':
        return '💪 High-end (${totalRamGB.value.toStringAsFixed(1)}GB) — Can run 3-7B models';
      case 'ultra':
        return '🚀 Ultra (${totalRamGB.value.toStringAsFixed(1)}GB) — Full performance mode';
      default:
        return '📱 ${totalRamGB.value.toStringAsFixed(1)}GB RAM detected';
    }
  }

  /// Estimated KV cache bytes for [contextSize] tokens.
  ///
  /// With a measured [kvBytesPerToken] (from GGUF metadata, see
  /// [estimatedKvBytesForFile]) this is model-accurate; otherwise
  /// falls back to the flat 2.5KB/token heuristic (~2-3KB).
  int estimatedKvBytes(int contextSize, {int? kvBytesPerToken}) =>
      (contextSize * (kvBytesPerToken ?? 2560)).toInt();

  /// Model-aware estimate: reads the GGUF header dims for [path]
  /// and sizes the KV cache as layers × kvHeads × headDim × 4
  /// bytes/token (FP16 K+V). Falls back to [estimatedKvBytes]
  /// when the file is unreadable / not GGUF.
  Future<int> estimatedKvBytesForFile(
      String path, int contextSize) async {
    int? perToken;
    try {
      perToken = (await readGgufKvDims(path))?.bytesPerToken;
    } catch (_) {}
    return estimatedKvBytes(contextSize, kvBytesPerToken: perToken);
  }

  bool canAllocateContextSize(int requested, {int fileBytes = 0}) {
    if (requested <= maxSafeContextSize) return true;
    final need = fileBytes + estimatedKvBytes(requested);
    final available = (availableRamGB.value * 1024 * 1024 * 1024).toInt();
    // Require at least 20% headroom
    return need < (available * 0.8).toInt();
  }
}
