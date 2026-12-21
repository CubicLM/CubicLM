part of '../inference_gguf.dart';

extension GgufEngineControl on GgufEngine {
  /// Stop the current generation, if any.
  Future<void> stop() async {
    if (_disposed) return;
    _idleTimer?.cancel();
    final stopCallback = _onStop;
    _onStop = null;
    stopCallback?.call();
    unawaited(_subscription?.cancel() ?? Future<void>.value());
    try {
      await _controller?.stop().timeout(const Duration(milliseconds: 800));
    } catch (_) {}
  }

  Future<ContextInfo?> getContextInfo() async {
    try {
      return await _controller?.getContextInfo();
    } catch (_) {
      return null;
    }
  }

  /// Unload the model and free native resources.
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    // Always attempt the native free: the Kotlin/C++ side can hold a model this
    // object never saw succeed (a load that threw partway still leaves g_model
    // resident), and skipping the free is what blocks all later loads until the
    // process restarts.
    try {
      await _controller?.dispose();
    } catch (_) {}
    unawaited(_loadProgressSub?.cancel() ?? Future<void>.value());
    _loadProgressSub = null;
    _controller = null;
  }
}
