part of '../inference_gguf.dart';

extension GgufEngineLifecycle on GgufEngine {
  /// Instantly activate an already-resident GGUF model in the native pool.
  /// Returns false when [modelPath] is not resident (caller falls back to a
  /// full load).
  Future<bool> switchActiveModel(String modelPath) async {
    try {
      // Assign the persistent controller so subsequent generate() calls run
      // on the llama path. Skipping this left _controller null after an
      // instant switch and generation failed with "No model loaded".
      final ctl = _controller ??= GgufEngine._sharedLlama;
      final ok = await ctl.switchTo(modelPath);
      if (ok) {        _idleTimer?.cancel();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Paths of GGUF models currently resident in the native pool.
  Future<List<String>> residentModels() async {
    try {
      return await GgufEngine._sharedLlama.residentModels();
    } catch (_) {
      return const [];
    }
  }

  /// Free one specific resident GGUF model (all slots stay otherwise).
  Future<void> freeResidentModel(String modelPath) async {
    try {
      await GgufEngine._sharedLlama.freeByPath(modelPath);
    } catch (_) {}
  }

}
