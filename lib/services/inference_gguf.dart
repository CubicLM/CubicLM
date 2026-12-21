import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';

import '../controllers/settings_controller.dart';
import 'app_log_service.dart';
import 'device_info_service.dart';
import 'inference_text.dart';
import 'inference_types.dart';
import 'package:get/get.dart';

part 'inference_gguf/gguf_control.dart';
part 'inference_gguf/gguf_generate.dart';
part 'inference_gguf/gguf_lifecycle.dart';
part 'inference_gguf/gguf_load.dart';

/// GGUF inference engine (llama.cpp) - owns the llama.cpp session
/// lifecycle: load, generate, KV guard, hard reset. LiteRT lives in
/// inference_litert.dart; the two engines share no mutable state,
/// so a GGUF edit can never break LiteRT and vice versa.

class GgufEngine {
  LlamaController? _controller;
  StreamSubscription? _subscription;
  StreamSubscription? _loadProgressSub;
  Timer? _idleTimer;
  void Function()? _onStop;
  bool _disposed = false;
  // Last successful GGUF load - used for hard-reset recovery.
  String? _lastModelPath;
  int _lastContextSize = 2048;
  String _lastDeviceTier = 'mid';
  bool _lastIsTensor = false;
  // Consecutive native decode failures across calls. Reset on success.
  int _decodeFailStreak = 0;

  /// Set while generate runs its post-failure self-retry so the nested
  /// call skips the gate (the outer call still holds it).
  bool _nestedNativeCall = false;

  /// Chain of in-flight native calls (completers, never errors).
  Completer<void>? _nativeGate;

  /// ONE shared LlamaController per process.
  ///
  /// Every LlamaController constructor registers itself as the global
  /// Flutter-side token/error handler. Constructing throwaway instances
  /// (e.g. for utility queries) silently steals that handler from the
  /// controller a live generation is streaming on, so tokens vanish and
  /// generation hangs until timeout. Always reuse this instance.
  static final LlamaController _sharedLlama = LlamaController();

  /// Pure overflow predicate: true when the upcoming call would push
  /// native KV past 90% of capacity. Retained as a tested utility
  /// (sessions now reset every call via [_resetNativeSession]).
  /// Public for unit tests.
  static bool needsContextClear({
    required int tokensUsed,
    required int contextSize,
    required int promptChars,
    required int maxTokens,
  }) {
    if (contextSize <= 0) return false;
    final estimate = promptChars ~/ 4 + 32;
    return tokensUsed + estimate + maxTokens > contextSize * 0.9;
  }

  /// Drops oldest history turns until the prompt fits [maxPromptChars]
  /// (keeps at least the 2 most recent). A prompt that alone exceeds the
  /// context can never decode — no sliding window saves it. Pure logic,
  /// public for unit tests.
  static List<Map<String, String>>? trimHistoryToFit({
    required List<Map<String, String>>? history,
    required int fixedChars,
    required int maxPromptChars,
  }) {
    if (history == null || history.isEmpty) return history;
    var total = (fixedChars * 1.1).toInt() +
        history.fold<int>(0, (a, m) => a + (m['content']?.length ?? 0));
    if (total <= maxPromptChars) return history;
    final trimmed = List<Map<String, String>>.of(history);
    while (trimmed.length > 2 && total > maxPromptChars) {
      total -= (trimmed.removeAt(0)['content']?.length ?? 0);
    }
    return trimmed;
  }

  /// Low-RAM load profile (pure logic, public for unit tests).
  ///
  /// Phones with <3GB free die when two GGUF models sit resident at once
  /// (mmap page-in spike + compute buffers + KV while the old model's
  /// pages are hot), so those loads evict every other resident first.
  /// Thread counts are clamped down for the same reason: each extra
  /// thread grows the native compute buffer.
  static bool shouldEvictPoolForRam(double availGb) =>
      availGb > 0 && availGb < 3.0;

  static int clampThreadsForRam({
    required int threads,
    required double availGb,
  }) {
    if (availGb <= 0 || availGb >= 3.0) return threads;
    // Below 1.5GB every thread's compute buffer matters: single thread.
    if (availGb < 1.5) return threads <= 1 ? threads : 1;
    // Below 2.5GB a second/third thread's buffers + a hot phone after
    // turn 1 push prefill over the edge (observed turn-2 death at
    // 2.1GB/3 threads): cap at 2.
    final cap = availGb < 2.5 ? 2 : 3;
    return threads <= cap ? threads : cap;
  }

  /// Prompt-processing batch by free RAM (pure logic, unit tested).
  /// The parallel prompt pass is the biggest transient spike after
  /// mmap page-in. Observed turn-2 prefill death at 2.1GB free with
  /// batch 256 — so the 128 tier now extends to 2.5GB. Unknown RAM
  /// (≤0) keeps the historic 512.
  static int resolveBatchSize(double availGb) {
    if (availGb > 0 && availGb < 2.5) return 128;
    if (availGb > 0 && availGb < 3.0) return 256;
    return 512;
  }

  /// Batch thread count by free RAM (pure logic, unit tested).
  /// Prompt-parallel work scales with threads. 1 thread halves the
  /// transient spike but makes prefill ~4x slower than release-era
  /// defaults — on 1.5–2.5GB phones that pushed a 300-token prefill
  /// past every first-token timeout (healthy prefill murdered as
  /// "Model did not respond"). 2 threads halves prefill time back
  /// (~35s) while keeping batch=128's small spike; <1.5GB stays at
  /// 1 thread. -1 keeps the native default (= generation threads).
  static int resolveBatchThreads(double availGb) {
    if (availGb > 0 && availGb < 1.5) return 1;
    if (availGb > 0 && availGb < 2.5) return 2;
    return -1;
  }
  /// Returns [contextSize] unchanged when already minimal.
  static int reducedContextForRetry(int contextSize) {
    if (contextSize <= 512) return contextSize;
    final halved = contextSize ~/ 2;
    return halved < 512 ? 512 : halved;
  }

  /// Acceleration override (pure logic, public for unit tests).
  ///
  /// 'cpu' always disables offload; 'gpu' forces full offload when Vulkan
  /// is present (else CPU fallback); anything else keeps [autoLayers].
  static int resolveGpuLayers({
    required String mode,
    required int autoLayers,
    required bool vulkanSupported,
  }) {
    if (mode == 'cpu') return 0;
    if (mode == 'gpu') return vulkanSupported ? 99 : 0;
    return autoLayers;
  }

  /// Fit-aware auto offload (pure logic, public for unit tests).
  ///
  /// Phone GPUs share unified memory with the CPU, so "flagship GPU"
  /// alone must not force full offload when RAM is tight (instant
  /// OOM, no catch possible). When the model file + KV cache + 20%
  /// headroom fits in free RAM → full offload (99) on any Vulkan GPU.
  /// Otherwise fall back to the tier heuristic ([gpuNum] ≥ 650 keeps
  /// the plugin's [recommendedLayers]); unknown RAM ([availBytes] ≤ 0)
  /// also falls back to the heuristic.
  static int resolveAutoGpuLayers({
    required bool vulkanSupported,
    required int gpuNum,
    required int recommendedLayers,
    required int fileBytes,
    required int kvBytes,
    required int availBytes,
  }) {
    if (!vulkanSupported) return 0;
    if (availBytes > 0 && fileBytes > 0) {
      final fullNeed = ((fileBytes + kvBytes) * 1.2).round();
      if (fullNeed <= availBytes) return 99;
    }
    if (gpuNum >= 650 && recommendedLayers > 0) return recommendedLayers;
    return 0;
  }

  double _availableRamGb() {
    try {
      if (Get.isRegistered<DeviceInfoService>()) {
        return Get.find<DeviceInfoService>().availableRamGB.value;
      }
    } catch (_) {}
    return 0;
  }

  /// Frees every resident GGUF model except [keepPath] so a low-RAM load
  /// never coexists with another model's pages. Best effort only.
  /// Returns the number of evicted residents (for the flushed load log).
  Future<int> _evictOtherResidents(String keepPath) async {
    var evicted = 0;
    try {
      final ctl = _controller ?? _sharedLlama;
      final residents = await ctl.residentModels();
      for (final p in residents) {
        if (p != keepPath) {
          try {
            await ctl.freeByPath(p);
            evicted++;
            print('[Inference] Low-RAM load: evicted resident $p');
          } catch (_) {}
        }
      }
    } catch (_) {}
    return evicted;
  }

  /// Frees the native slot and reloads the last GGUF model from scratch —
  /// guaranteed-clean KV. Used once per call after repeated decode
  /// failures (soft clearContext wasn't enough).
  Future<bool> _hardReloadGguf() async {
    final path = _lastModelPath;
    final ctl = _controller;
    if (path == null || ctl == null) return false;
    try {
      print(
          '[Inference] Hard reset: freeing + reloading model after repeated decode failures.');
      try {
        await ctl.freeByPath(path);
      } catch (_) {}
      final r = await loadModel(
        modelPath: path,
        contextSize: _lastContextSize,
        deviceTier: _lastDeviceTier,
        isTensorSoC: _lastIsTensor,
      );
      return r.success;
    } catch (e) {
      print('[Inference] Hard reset failed: $e');
      return false;
    }
  }

  /// Resets the native KV session before EVERY call (not just when full).
  ///
  /// The native layer never clears between calls: it decodes each new
  /// prompt appended after the previous KV, while Dart re-sends the FULL
  /// history every turn. Without this reset the model sees everything
  /// twice (history + answer + history + answer + new message) and small
  /// models collapse into regurgitating their previous reply verbatim.
  /// Dart re-sends full history by design (edit/regenerate/branch rewrite
  /// it arbitrarily), so dropping native state loses nothing — the
  /// prefill recomputes exactly what was sent. Best effort: a failed
  /// reset must never block generation.
  Future<void> _resetNativeSession() async {
    try {
      // Fully stop any in-flight native run first: clearContext under an
      // active decode is the observed SIGSEGV path (gate may have been
      // released by a timeout while native was still mid-batch).
      await _controller?.stop().timeout(const Duration(seconds: 3));
    } catch (_) {}
    try {
      await _controller?.clearContext();
    } catch (_) {
      // Best effort only — a failed reset must never block generation.
    }
  }

  double _normalizeProgress(double progress) {
    if (progress.isNaN || progress.isInfinite) return 0.0;
    final normalized = progress > 1 ? progress / 100 : progress;
    return normalized.clamp(0.0, 1.0).toDouble();
  }

  int _extractGpuModel(String gpuName) {
    final match = RegExp(r'(\d{3})').firstMatch(gpuName.toLowerCase());
    return match != null ? (int.tryParse(match.group(1)!) ?? 0) : 0;
  }

  List<ChatMessage> _buildChatMessages(
    String prompt,
    List<Map<String, String>>? history,
    String systemPrompt, {
    String? imagePath,
  }) {
    final messages = <ChatMessage>[];
    messages.add(ChatMessage(role: 'system', content: systemPrompt));

    if (history != null && history.isNotEmpty) {
      var recent = history.length > 16
          ? history.sublist(history.length - 16)
          : List.of(history);
      if (recent.isNotEmpty &&
          recent.last['role'] == 'user' &&
          recent.last['content'] == prompt) {
        recent = recent.sublist(0, recent.length - 1);
      }
      for (final msg in recent) {
        final content = msg['content'] ?? '';
        messages
            .add(ChatMessage(role: msg['role'] ?? 'user', content: content));
      }
    }

    messages
        .add(ChatMessage(role: 'user', content: prompt, imagePath: imagePath));
    return messages;
  }

  String _buildPrompt(
    String userMessage,
    List<Map<String, String>>? history,
    String systemPrompt,
    String modelName,
  ) {
    // Auto-detect template from model name
    final name = modelName.toLowerCase();
    if (name.contains('gemma')) {
      return _buildGemma(userMessage, history, systemPrompt);
    }
    if (name.contains('llama-3') || name.contains('llama3')) {
      return _buildLlama3(userMessage, history, systemPrompt);
    }
    return _buildChatML(userMessage, history, systemPrompt);
  }

  String _buildChatML(
      String msg, List<Map<String, String>>? history, String sys) {
    final buf = StringBuffer();
    buf.write('<|im_start|>system\n$sys<|im_end|>\n');
    if (history != null) {
      final recent =
          history.length > 8 ? history.sublist(history.length - 8) : history;
      for (final m in recent) {
        final content = m['content'] ?? '';
        final trunc =
            content.length > 300 ? '${content.substring(0, 300)}...' : content;
        buf.write('<|im_start|>${m['role'] ?? 'user'}\n$trunc<|im_end|>\n');
      }
    }
    buf.write('<|im_start|>user\n$msg<|im_end|>\n<|im_start|>assistant\n');
    return buf.toString();
  }

  String _buildGemma(
      String msg, List<Map<String, String>>? history, String sys) {
    final buf = StringBuffer();
    buf.write(
        '<start_of_turn>user\n$sys<end_of_turn>\n<start_of_turn>model\nUnderstood.<end_of_turn>\n');
    if (history != null) {
      final recent =
          history.length > 4 ? history.sublist(history.length - 4) : history;
      for (final m in recent) {
        final role = m['role'] == 'assistant' ? 'model' : 'user';
        final content = m['content'] ?? '';
        final trunc =
            content.length > 300 ? '${content.substring(0, 300)}...' : content;
        buf.write('<start_of_turn>$role\n$trunc<end_of_turn>\n');
      }
    }
    buf.write('<start_of_turn>user\n$msg<end_of_turn>\n<start_of_turn>model\n');
    return buf.toString();
  }

  String _buildLlama3(
      String msg, List<Map<String, String>>? history, String sys) {
    final buf = StringBuffer();
    buf.write(
        '<|begin_of_text|><|start_header_id|>system<|end_header_id|>\n\n$sys<|eot_id|>');
    if (history != null) {
      final recent =
          history.length > 4 ? history.sublist(history.length - 4) : history;
      for (final m in recent) {
        final content = m['content'] ?? '';
        final trunc =
            content.length > 300 ? '${content.substring(0, 300)}...' : content;
        buf.write(
            '<|start_header_id|>${m['role'] ?? 'user'}<|end_header_id|>\n\n$trunc<|eot_id|>');
      }
    }
    buf.write(
        '<|start_header_id|>user<|end_header_id|>\n\n$msg<|eot_id|><|start_header_id|>assistant<|end_header_id|>\n\n');
    return buf.toString();
  }

}
