/// Unload, stop, idle wait, conversation reset, context refresh.
///
/// Split from `inference_service.dart` - behavior is unchanged.
/// Contains: unloadModel(), stopGeneration(), waitForIdle(), resetConversation(), refreshContextInfo()
part of '../inference_service.dart';

extension InferenceServiceLifecycle on InferenceService {
  Future<void> unloadModel() async {
    // Serialize with an in-progress load/unload instead of mutating the
    // engine underneath it.
    while (_modelChangeInProgress) {
      final done = _modelChangeDone;
      if (done == null) break;
      await done.future;
    }
    _modelChangeInProgress = true;
    _modelChangeDone = Completer<void>();
    final unloadWatch = Stopwatch()..start();
    try {
      await _unloadModelInternal();
      unloadWatch.stop();
      lastModelUnloadMs.value = unloadWatch.elapsedMilliseconds;
      await _hive.setSetting(
          'last_model_unload_ms', lastModelUnloadMs.value);
    } finally {
      _modelChangeInProgress = false;
      final done = _modelChangeDone;
      _modelChangeDone = null;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  /// Unloads while the caller holds [_modelChangeInProgress].
  Future<void> _unloadModelInternal() async {
    // Stop and drain while _engine still points at the live engine, so the
    // native stop/dispose order is safe and no generation is in flight when
    // the engine is detached.
    await _drainGeneration();
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      try {
        await engine.dispose();
      } catch (_) {}
    }
    // Windows sidecar has no engine object — stop the child process.
    if (_server != null) {
      try {
        await _server!.stop();
      } catch (_) {}
      _serverCtx = 0;
    }
    isModelLoaded.value = false;
    isVisionLoaded.value = false;
    loadedModelName.value = '';
    // The freed RAM returns to the pool — drop the stale before/after.
    try {
      if (Get.isRegistered<DeviceInfoService>()) {
        Get.find<DeviceInfoService>().clearLoadSnapshot();
      }
    } catch (_) {}
    loadingModelName.value = '';
    loadedModelRuntime.value = '';
    loadedBackend.value = '';
    gpuLayersUsed.value = 0;
    isGpuAccelerated.value = false;
    gpuName.value = '';
    contextTokensUsed.value = 0;
    contextTokensTotal.value = 0;
    residentTextModels.assignAll(<String>[]);
    // _sessionNativeRuntime is intentionally NOT cleared. Unloading frees the
    // model, but the runtime's .so files stay loaded in the process for its
    // lifetime, so the cross-runtime guard must keep firing after an unload.
  }

  Future<void> stopGeneration() =>
      _stopGenerationCore(allowDuringModelChange: false);

  /// Core stop logic. [_drainGeneration] calls this with
  /// [allowDuringModelChange] while it holds the model-change lock so an
  /// unload can still stop a live generation before disposing the engine.
  Future<void> _stopGenerationCore(
      {required bool allowDuringModelChange}) async {
    // Invalidate the running generation first: its late tokens and
    // post-processing become no-ops, and UI state resets synchronously.
    _generationToken++;
    isGenerating.value = false;
    tokenCount.value = 0;
    generationSource.value = '';
    streamingText.value = '';
    _server?.abortChat();
    final engine = _engine;
    if (engine == null) return;
    // A model swap keeps the old engine attached until its own drain/stop and
    // dispose complete, and a conversation reset owns the live conversation.
    // A public stop (e.g. openChat during a load) must not race those native
    // mutations; there is no generation of ours left to stop in that window.
    if (!allowDuringModelChange &&
        (_modelChangeInProgress ||
            isLoadingModel.value ||
            _resettingConversation)) {
      return;
    }
    final pending = _pendingStop;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
      return;
    }
    _markBusy();
    late final Future<void> stopFuture;
    stopFuture = () async {
      try {
        await engine.stop().timeout(debugEngineStopTimeout);
      } catch (_) {}
    }();
    _pendingStop = stopFuture;
    try {
      await stopFuture;
    } finally {
      if (identical(_pendingStop, stopFuture)) {
        _pendingStop = null;
        _markIdleIfDone();
      }
    }
  }

  /// Waits until no generation, engine stop, or conversation reset is in
  /// flight. Returns true when idle, false on timeout. A fresh user turn
  /// waits on this after stopping stale background work — starting a new
  /// native generation while the old one still tears down can abort the
  /// process on low-RAM devices.
  Future<bool> waitForIdle(
      {Duration timeout = const Duration(seconds: 4)}) async {
    final deadline = DateTime.now().add(timeout);
    while (_hasActiveWork) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) return false;
      final idle = _idle.future;
      try {
        await idle.timeout(remaining);
      } on TimeoutException {
        return !_hasActiveWork;
      }
    }
    return true;
  }

  /// Reset the native conversation context. Call this whenever the user
  /// switches to a different chat session so old context doesn't leak.
  Future<void> resetConversation() async {
    if (_resettingConversation) return;
    // Never dispose/replace the live conversation while a run or stop is
    // still active — stop and wait for real teardown first.
    if (isGenerating.value ||
        _activeGenerations > 0 ||
        _pendingStop != null) {
      await stopGeneration();
      final idle = await waitForIdle(timeout: debugGenerationStopWait);
      if (!idle) return;
    }
    if (_modelChangeInProgress ||
        isLoadingModel.value ||
        !isModelLoaded.value) {
      return;
    }
    final engine = _engine;
    if (engine == null) return;
    _resettingConversation = true;
    _markBusy();
    try {
      await engine.resetConversation();
    } finally {
      _resettingConversation = false;
      _markIdleIfDone();
    }
  }

  Future<void> refreshContextInfo() => _refreshContextInfoGuarded();

  /// Reads engine context info. Public calls are skipped while a generation,
  /// stop, reset, or model change is in flight; the post-generation refresh
  /// passes its [runToken] and is rejected if a stop/swap superseded it.
  Future<void> _refreshContextInfoGuarded({int? runToken}) async {
    if (runToken != null && runToken != _generationToken) return;
    if (runToken == null &&
        (_modelChangeInProgress ||
            isLoadingModel.value ||
            _hasActiveWork ||
            isGenerating.value)) {
      return;
    }
    if (_supportsLocalServer && _serverActive) {
      // No native info channel on the sidecar: keep the load-time
      // window, usage is estimated per turn in generate().
      contextTokensTotal.value = _serverCtx;
      return;
    }
    final engine = _engine;
    if (!supportsLocalInference || engine == null || !isModelLoaded.value) {
      return;
    }
    final info = await engine.getContextInfo();
    if (info == null) return;
    if (runToken != null && runToken != _generationToken) return;
    if (runToken == null &&
        (_modelChangeInProgress ||
            isLoadingModel.value ||
            _hasActiveWork ||
            !isModelLoaded.value)) {
      return;
    }
    if (!identical(_engine, engine) || !isModelLoaded.value) return;
    contextTokensUsed.value = info.tokensUsed;
    contextTokensTotal.value = info.contextSize;
  }
}
