/// Engine dispatch, tensor detection, runtime routing.
///
/// Split from `inference_service.dart` - behavior is unchanged.
/// Contains: _loadModelOnEngine(), _normalizeProgress(), _runtimeFor()
part of '../inference_service.dart';

extension InferenceServiceEngine on InferenceService {
  Future<LoadResult> _loadModelOnEngine({
    required String modelPath,
    required String? modelRuntime,
    required int contextSize,
    required String deviceTier,
    bool isTensorSoC = false,
    int fileBytes = 0,
    required String liteRtPerformanceMode,
    required bool forceLiteRtCpu,
    required bool clearLiteRtCache,
    required bool markLiteRtGpuPending,
    required bool enableLiteRtVision,
  }) async {
    var gpuLoadFailed = false;
    try {
      if (markLiteRtGpuPending) {
        await _hive.setSetting(AppConstants.keyLiteRtGpuLoadPending, true);
      }
      final result = await _engine!.loadModel(
        modelPath: modelPath,
        modelRuntime: modelRuntime,
        contextSize: contextSize,
        deviceTier: deviceTier,
        isTensorSoC: isTensorSoC,
        fileBytes: fileBytes,
        liteRtPerformanceMode: liteRtPerformanceMode,
        forceLiteRtCpu: forceLiteRtCpu,
        clearLiteRtCache: clearLiteRtCache,
        enableLiteRtVision: enableLiteRtVision,
        onProgress: (p) => modelLoadProgress.value = _normalizeProgress(p),
      );
      if (result.success ||
          !markLiteRtGpuPending ||
          liteRtPerformanceMode != 'auto_fast') {
      return result;
      }

      await _hive.setSetting(AppConstants.keyLiteRtGpuLoadPending, false);
      await _hive.setSetting(AppConstants.keyLiteRtGpuCrashDetected, true);
      modelLoadProgress.value = 0.0;
      return await _engine!.loadModel(
        modelPath: modelPath,
        modelRuntime: modelRuntime,
        contextSize: contextSize,
        deviceTier: deviceTier,
        isTensorSoC: isTensorSoC,
        fileBytes: fileBytes,
        liteRtPerformanceMode: liteRtPerformanceMode,
        forceLiteRtCpu: true,
        clearLiteRtCache: true,
        enableLiteRtVision: enableLiteRtVision,
        onProgress: (p) => modelLoadProgress.value = _normalizeProgress(p),
      );
    } catch (e) {
      // Some .litertlm files embed a weights section offset that the
      // native engine only supports on the GPU backend. When a CPU-first
      // attempt (cpu_safe mode, or a sticky gpuCrashDetected flag) hits
      // that, CPU can never succeed — retry once on GPU.
      if (forceLiteRtCpu &&
          e.toString().contains('Weights section offset')) {
        try {
          modelLoadProgress.value = 0.0;
          return await _engine!.loadModel(
            modelPath: modelPath,
            modelRuntime: modelRuntime,
            contextSize: contextSize,
            deviceTier: deviceTier,
            isTensorSoC: isTensorSoC,
            fileBytes: fileBytes,
            liteRtPerformanceMode: 'auto_fast',
            forceLiteRtCpu: false,
            clearLiteRtCache: true,
            enableLiteRtVision: enableLiteRtVision,
            onProgress: (p) => modelLoadProgress.value = _normalizeProgress(p),
          );
        } catch (gpuError) {
          return LoadResult(
            success: false,
            message: 'ERROR: This LiteRT model requires the GPU backend '
                '(its weights use a GPU-only section offset), but GPU load '
                'failed too: $gpuError',
          );
        }
      }
      if (markLiteRtGpuPending && liteRtPerformanceMode == 'auto_fast') {
        await _hive.setSetting(AppConstants.keyLiteRtGpuLoadPending, false);
        await _hive.setSetting(AppConstants.keyLiteRtGpuCrashDetected, true);
    try {
          modelLoadProgress.value = 0.0;
          return await _engine!.loadModel(
            modelPath: modelPath,
            modelRuntime: modelRuntime,
            contextSize: contextSize,
            deviceTier: deviceTier,
            isTensorSoC: isTensorSoC,
            fileBytes: fileBytes,
            liteRtPerformanceMode: liteRtPerformanceMode,
            forceLiteRtCpu: true,
            clearLiteRtCache: true,
            enableLiteRtVision: enableLiteRtVision,
            onProgress: (p) => modelLoadProgress.value = _normalizeProgress(p),
          );
        } catch (cpuError) {
          final needsGpu = cpuError
              .toString()
              .contains('Weights section offset');
          return LoadResult(
            success: false,
            message: 'ERROR: Failed to load model - $cpuError'
                '${needsGpu ? ' (this LiteRT model requires the GPU backend — try LiteRT performance mode Auto/GPU in Settings → Parameters)' : ''}',
          );
        }
      }
      gpuLoadFailed = true;
      return LoadResult(
        success: false,
        message: 'ERROR: Failed to load model - $e',
      );
    } finally {
      if (markLiteRtGpuPending) {
        if (gpuLoadFailed) {
          await _hive.setSetting(AppConstants.keyLiteRtGpuCrashDetected, true);
        }
        await _hive.setSetting(AppConstants.keyLiteRtGpuLoadPending, false);
      }
    }
  }

  double _normalizeProgress(double progress) {
    if (progress.isNaN || progress.isInfinite) return 0.0;
    final normalized = progress > 1 ? progress / 100 : progress;
    return normalized.clamp(0.0, 1.0).toDouble();
  }

  String _runtimeFor(String modelPath, String? modelRuntime) {
    final runtime = modelRuntime?.toLowerCase();
    if (runtime == 'litert' || runtime == 'llama') return runtime!;
    return modelPath.toLowerCase().endsWith('.litertlm') ? 'litert' : 'llama';
  }
}
