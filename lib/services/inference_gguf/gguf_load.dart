part of '../inference_gguf.dart';

extension GgufEngineLoad on GgufEngine {
  /// Load a GGUF model into the native pool (GPU detect, thread tuning,
  /// progress reporting included).
  Future<LoadResult> loadModel({
    required String modelPath,
    required int contextSize,
    required String deviceTier,
    bool isTensorSoC = false,
    int fileBytes = 0,
    void Function(double)? onProgress,
  }) async {
    _disposed = false;
    _controller ??= GgufEngine._sharedLlama;

    // ── GPU Detection ──
    int gpuLayers = 0;
    String gpuNameStr = '';
    var vulkanSupported = false;

    try {
      final gpu = await _controller!.detectGpu();
      gpuNameStr = gpu.gpuName;
      vulkanSupported = gpu.vulkanSupported;

      print('[Inference] GPU: ${gpu.gpuName}');
      print('[Inference]   Vulkan: ${gpu.vulkanSupported}');
      print('[Inference]   Free RAM: ${gpu.freeRamBytes ~/ 1024 ~/ 1024}MB');
      print('[Inference]   Recommended layers: ${gpu.recommendedGpuLayers}');

      // Fit-aware auto offload: file + KV + headroom vs free RAM beats
      // the fixed tier table (a tight flagship falls back instead of
      // OOM-ing; a roomy upper-mid chip gets full offload). [fileBytes]
      // arrives from the facade (0 = unknown → tier heuristic).
      var kvBytes = 0;
      try {
        if (Get.isRegistered<DeviceInfoService>()) {
          // Model-aware when the GGUF header is readable; the
          // helper falls back to the flat heuristic otherwise.
          kvBytes = await Get.find<DeviceInfoService>()
              .estimatedKvBytesForFile(modelPath, contextSize);
        }
      } catch (_) {}
      final gpuNum = _extractGpuModel(gpu.gpuName);
      gpuLayers = GgufEngine.resolveAutoGpuLayers(
        vulkanSupported: gpu.vulkanSupported,
        gpuNum: gpuNum,
        recommendedLayers: gpu.recommendedGpuLayers,
        fileBytes: fileBytes,
        kvBytes: kvBytes,
        availBytes: gpu.freeRamBytes,
      );
      print('[Inference] Auto offload → $gpuLayers layers '
          '(file=${fileBytes ~/ 1024 ~/ 1024}MB, '
          'kv=${kvBytes ~/ 1024 ~/ 1024}MB, free=${gpu.freeRamBytes ~/ 1024 ~/ 1024}MB)');
    } catch (e) {
      print('[Inference] GPU detection failed: $e — CPU fallback');
    }

    // ── User acceleration override (Settings › Parameters) ──
    // 'cpu' forces CPU (stability / diagnosing GPU crashes), 'gpu' forces
    // full offload when Vulkan is present, 'auto' keeps the tier heuristic.
    // Large-model mode forces CPU regardless. Takes effect on load — a
    // resident model is NOT reloaded automatically.
    final settings = Get.find<SettingsController>();
    final largeMode = settings.largeModelMode.value;
    try {
      final accelMode =
          largeMode ? 'cpu' : settings.ggufAccelMode.value;
      final resolved = GgufEngine.resolveGpuLayers(
        mode: accelMode,
        autoLayers: gpuLayers,
        vulkanSupported: vulkanSupported,
      );
      if (resolved != gpuLayers) {
        print('[Inference] Accel mode $accelMode — GPU layers $gpuLayers → $resolved');
        gpuLayers = resolved;
      }
    } catch (e) {
      print('[Inference] Accel override unread: $e — keeping auto result');
    }

    // ── Thread Tuning ──
    int threads;

    if (settings.autoAdjustThreads.value) {
      threads = settings.recommendedThreads;
    } else if (gpuLayers > 0) {
      threads = deviceTier == 'ultra'
          ? 4
          : deviceTier == 'high'
              ? 4
              : 4;
    } else {
      threads = deviceTier == 'ultra'
          ? 6
          : deviceTier == 'high'
              ? 5
              : deviceTier == 'mid'
                  ? 4
                  : 3;
    }

    // Google Tensor SoC (Pixel 6/7/8) has known Q4_K_M dequant bugs
    // that corrupt logits at >1 thread on Gemma models. Force single-threaded
    // to eliminate KV cache races in the quantization dot-product path.
    final modelName = modelPath.toLowerCase();
    if (isTensorSoC && modelName.contains('gemma')) {
      threads = 1;
      print(
          '[Inference] Tensor SoC + Gemma detected — forcing single-threaded inference');
    }

    // ── Low-RAM profile: evict pool + clamp threads ──
    // <3GB free: a second resident model plus this load's page-in spike
    // is what kills the process on 4–6GB phones (instant death, no
    // catch possible) — free the others BEFORE touching native memory.
    // Large-model mode forces the same treatment unconditionally.
    final availGb = _availableRamGb();
    final lowRam = GgufEngine.shouldEvictPoolForRam(availGb) || largeMode;
    var evicted = 0;
    if (lowRam) {
      evicted = await _evictOtherResidents(modelPath);
    }
    // Below 2GB free, also drop decoded-image caches: they can hold
    // tens of MB of app RSS that the native load needs more urgently.
    if (availGb > 0 && availGb < 2.0) {
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } catch (_) {}
    }
    final clampedThreads =
        GgufEngine.clampThreadsForRam(threads: threads, availGb: availGb);
    if (clampedThreads != threads) {
      print(
          '[Inference] Low-RAM load (${availGb.toStringAsFixed(1)}GB free) — threads $threads → $clampedThreads');
    }
    threads = clampedThreads;
    // Large-model mode: cap at 2 threads on top — each extra thread
    // grows the native compute buffer that big models can't spare.
    if (largeMode && threads > 2) {
      print('[Inference] Large-model mode — threads $threads → 2');
      threads = 2;
    }
    // Flush the load profile to disk BEFORE the native call: if the
    // process dies inside it, this is the post-mortem evidence of what
    // the low-RAM path actually did (in-memory prints die with it).
    try {
      final log = Get.find<AppLogService>();
      log.info(
        '[Inference] Native load profile: ${availGb.toStringAsFixed(1)}GB free, '
        'evicted=$evicted, threads=$threads, ctx=$contextSize, gpu=$gpuLayers',
        category: LogCategory.model,
      );
      await log.flush();
    } catch (_) {}

    // ── Prompt batch by free RAM ──
    // Set before the native load: the parallel prompt pass is the
    // biggest transient spike, and small batches keep 4-6GB phones
    // alive through it. No-op where the native side is absent.
    final batchSize = GgufEngine.resolveBatchSize(availGb);
    final batchThreads = GgufEngine.resolveBatchThreads(availGb);
    try {
      await _controller!
          .setBatchSize(batchSize, nBatchThreads: batchThreads);
    } catch (_) {}
    print('[Inference] Batch size → $batchSize (threads $batchThreads, '
        'free RAM ${availGb.toStringAsFixed(1)}GB)');

    // ── Load Progress ──
    await _loadProgressSub?.cancel();
    _loadProgressSub = null;
    try {
      _loadProgressSub = _controller!.loadProgress.listen((progress) {
        onProgress?.call(_normalizeProgress(progress));
      });
    } catch (_) {}

    // ── Load ──
    // No "did the load succeed?" flag is tracked here on purpose. The Kotlin
    // side flips its own isModelLoaded during this call, so a load that throws
    // partway (OOM, corrupt file, GPU fallback) leaves a model resident that
    // Dart never saw succeed. dispose() therefore always frees natively, and
    // LlamaController.loadModel frees any resident model before loading.
    var effCtx = contextSize;
    var effThreads = threads;
    try {
      await _controller!.loadModel(
        modelPath: modelPath,
        threads: effThreads,
        contextSize: effCtx,
        gpuLayers: gpuLayers,
      );
    } catch (e) {
      // One reduced-footprint retry before surfacing the error: evict the
      // pool, halve the context, drop to 2 threads. A load that throws
      // (e.g. "Failed to create context") is usually transient memory
      // pressure, not a bad file — the RAM gate already blocked hopeless
      // ones outright.
      final retryCtx = GgufEngine.reducedContextForRetry(effCtx);
      final retryThreads = effThreads > 2 ? 2 : effThreads;
      if (retryCtx >= effCtx && retryThreads >= effThreads) rethrow;
      print(
          '[Inference] Load failed ($e) — retrying once with ctx=$retryCtx, threads=$retryThreads after pool eviction.');
      await _evictOtherResidents(modelPath);
      try {
        await _controller!.setBatchSize(
            batchSize ~/ 2 < 64 ? 64 : batchSize ~/ 2,
            nBatchThreads: 1);
      } catch (_) {}
      try {
        final log = Get.find<AppLogService>();
        log.info(
          '[Inference] Retrying native load once: ctx=$retryCtx, threads=$retryThreads.',
          category: LogCategory.model,
        );
        await log.flush();
      } catch (_) {}
      await _controller!.loadModel(
        modelPath: modelPath,
        threads: retryThreads,
        contextSize: retryCtx,
        gpuLayers: gpuLayers,
      );
      effCtx = retryCtx;
      effThreads = retryThreads;
    }
    // Remember for hard-reset recovery (repeated native decode failures).
    _lastModelPath = modelPath;
    _lastContextSize = effCtx;
    _lastDeviceTier = deviceTier;
    _lastIsTensor = isTensorSoC;
    _decodeFailStreak = 0;

    final accel = gpuLayers > 0
        ? 'GPU ($gpuLayers layers, $gpuNameStr)'
        : 'CPU ($effThreads threads)';
    print('[Inference] ✓ Model loaded: $accel, ctx=$effCtx');

    return LoadResult(
      success: true,
      message: 'Model loaded ($accel).',
      gpuName: gpuNameStr,
      gpuLayers: gpuLayers,
      runtime: 'llama',
      backend: gpuLayers > 0 ? 'gpu' : 'cpu',
    );
  }

}
