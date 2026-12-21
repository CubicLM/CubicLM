part of '../inference_gguf.dart';

extension GgufEngineGenerate on GgufEngine {
  Future<String> generate({
    required String prompt,
    List<Map<String, String>>? conversationHistory,
    required String systemPrompt,
    required String modelName,
    required int maxTokens,
    required double temperature,
    double? topP,
    int? topK,
    double? repeatPenalty,
    String? imagePath,
    String? audioPath,
    void Function(String token)? onToken,
  }) async {

    if (_controller == null) throw Exception('No model loaded');
    if (imagePath != null && imagePath.isNotEmpty) {
      return 'GGUF image input is not available in this build yet. This llama runtime is text-only right now: it does not load a matching mmproj vision projector or send image pixels into llama.cpp. Use a LiteRT vision model for image understanding.';
    }
    if (audioPath != null && audioPath.isNotEmpty) {
      return 'GGUF audio input is not available in this build yet. Text files can be read when their content is attached, but audio needs a model/runtime path that supports audio input.';
    }

    // Serialize native generations: llama.cpp contexts die with SIGSEGV
    // on overlapping decodes (observed turn-2 death). A newcomer waits
    // for the in-flight call (bounded); only a stuck holder (>45s past
    // every timeout) yields a clean busy-error instead of overlapping.
    if (!_nestedNativeCall) {
      var waited = 0;
      while (_nativeGate != null) {
        if (waited >= 45) {
          return 'ERROR: Engine is busy finishing the previous reply — wait a moment and send again.';
        }
        try {
          await _nativeGate!.future.timeout(const Duration(seconds: 2));
        } catch (_) {}
        waited += 2;
      }
      if (waited > 0) {
        print('[Inference] Native gate waited ${waited}s for in-flight call.');
      }
      _nativeGate = Completer<void>();
    }
    try {
      return await _generateInner(
        prompt: prompt,
        conversationHistory: conversationHistory,
        systemPrompt: systemPrompt,
        modelName: modelName,
        maxTokens: maxTokens,
        temperature: temperature,
        topP: topP,
        topK: topK,
        repeatPenalty: repeatPenalty,
        imagePath: imagePath,
        audioPath: audioPath,
        onToken: onToken,
      );
    } finally {
      if (!_nestedNativeCall) {
        final gate = _nativeGate;
        _nativeGate = null;
        if (gate != null && !gate.isCompleted) gate.complete();
      }
    }
  }

  Future<String> _generateInner({
    required String prompt,
    List<Map<String, String>>? conversationHistory,
    required String systemPrompt,
    required String modelName,
    required int maxTokens,
    required double temperature,
    double? topP,
    int? topK,
    double? repeatPenalty,
    String? imagePath,
    String? audioPath,
    void Function(String token)? onToken,
  }) async {
    final p = topP ?? 0.9;
    final k = topK ?? 40;
    final r = repeatPenalty ?? 1.1;
    final completer = Completer<String>();
    final buffer = StringBuffer();
    bool completed = false;
    bool retried = false;
    // Lifecycle timestamps for the post-mortem outcome line: prefill vs
    // total time is what separates "slow phone" from "hung engine".
    // (tokenCount lives up here too so finish() can report it — it is
    // only mutated in the stream callbacks below.)
    final genStart = DateTime.now();
    DateTime? firstTokenAt;
    var tokenCount = 0;

    void finish(String result) {
      if (!completed && !_disposed) {
        completed = true;
        if (!result.startsWith('ERROR')) _decodeFailStreak = 0;
        _idleTimer?.cancel();
        _subscription?.cancel();
        _onStop = null;
        // One structured outcome row per generation: tokens, wall time,
        // first-token latency (prefill cost), and ok vs which error.
        // Post-mortem, this single row answers "did prefill fit the
        // timeout?" without correlating native batch logs by hand.
        try {
          final totalS =
              DateTime.now().difference(genStart).inMilliseconds / 1000.0;
          final firstS = firstTokenAt == null
              ? 'NO-TOKEN'
              : '${(firstTokenAt!.difference(genStart).inMilliseconds / 1000.0).toStringAsFixed(1)}s';
          final outcome = result.startsWith('ERROR')
              ? result.split('\n').first
              : 'ok';
          Get.find<AppLogService>().info(
            '[Inference] generate finished: tokens=$tokenCount total=${totalS.toStringAsFixed(1)}s firstToken=$firstS result=$outcome',
            category: LogCategory.model,
          );
        } catch (_) {}
        // Hold the completer until native has actually left nativeGenerate.
        // The generate() gate releases only after completer completes —
        // completing while llama_decode still runs lets the next call
        // clearContext under the live graph (SIGSEGV in mul_mat).
        () async {
          try {
            await _controller?.stop().timeout(const Duration(seconds: 5));
          } catch (_) {}
          if (!completer.isCompleted) completer.complete(result);
        }();
      }
    }

    _onStop = () {
      finish(buffer.toString());
    };

    // ── Use generateChat() for native template handling ──
    Stream<String>? stream;
    try {
      // Cap the prompt: a single prompt bigger than the context can NEVER
      // fit (no sliding window saves it) — trim oldest history first.
      var history = conversationHistory;
      try {
        final probe = await _controller?.getContextInfo();
        final ctx = probe?.contextSize ?? 0;
        if (ctx > 0) {
          final trimmed = GgufEngine.trimHistoryToFit(
            history: history,
            fixedChars: systemPrompt.length + prompt.length,
            maxPromptChars: (ctx * 0.75 * 4).toInt(),
          );
          if (!identical(trimmed, history)) {
            print(
                '[Inference] Prompt too big for ctx=$ctx — trimmed history ${(history?.length ?? 0)} → ${trimmed?.length ?? 0} turns.');
          }
          history = trimmed;
        }
      } catch (_) {}
      final messages = _buildChatMessages(
          prompt, history, systemPrompt,
          imagePath: imagePath);
      // Fresh native session for every call (see _resetNativeSession):
      // the prefill below decodes exactly these messages from position 0.
      await _resetNativeSession();
      // Small on-device models tend to rehash their own previous answer
      // on weak follow-ups ("then", "and?"). A gentle presence/frequency
      // penalty plus a wider penalty window pushes novel phrasing without
      // stiffening output; the user's repeat-penalty slider still applies
      // on top via [r].
      stream = _controller!.generateChat(
        messages: messages,
        template: null,
        maxTokens: maxTokens,
        temperature: temperature,
        topP: p,
        topK: k,
        minP: 0.05,
        repeatPenalty: r,
        frequencyPenalty: 0.1,
        presencePenalty: 0.2,
        repeatLastN: 128,
      );
      print('[Inference] generateChat() started (${messages.length} messages)');
    } catch (e) {
      print('[Inference] generateChat() failed: $e — fallback to generate()');
      try {
        await _controller?.stop();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 100));
      // The fallback path decodes the full prompt itself: reset the
      // native session first, otherwise it prefills onto stale KV
      // (duplicate context at best, out-of-range cells at worst).
      try {
        await _resetNativeSession();
      } catch (_) {}
      final fullPrompt =
          _buildPrompt(prompt, conversationHistory, systemPrompt, modelName);
      stream = _controller!.generate(
        prompt: fullPrompt,
        maxTokens: maxTokens,
        temperature: temperature,
        topP: p,
        topK: k,
        minP: 0.05,
        repeatPenalty: r,
        frequencyPenalty: 0.1,
        presencePenalty: 0.2,
        repeatLastN: 128,
      );
    }

    _subscription = stream.listen(
      (token) {
        if (tokenCount == 0) {
          firstTokenAt = DateTime.now();
          print('[Inference] ✓ FIRST TOKEN received! Prefill done.');
        }
        final clean = sanitizeGemmaGarbage(token);
        if (clean.isEmpty) return;
        buffer.write(clean);
        tokenCount++;
        onToken?.call(clean);
        _idleTimer?.cancel();
        _idleTimer = Timer(const Duration(seconds: 5), () {
          print('[Inference] Idle timeout — $tokenCount tokens');
          finish(buffer.toString());
        });
      },
      onDone: () {
        print('[Inference] Stream onDone — $tokenCount tokens total');
        finish(buffer.toString());
      },
      onError: (error) async {
        print('[Inference] Stream error: $error');
        final msg = error.toString();
        final isDecode = msg.contains('decode prompt') || msg.contains('decode');
        if (isDecode) {
          _decodeFailStreak++;
          // Native KV overflowed despite the pre-check (race between
          // calls). Self-heal so the NEXT call works.
          try {
            await _controller?.clearContext();
          } catch (_) {}
          // Twice in a row = native state is corrupt beyond a soft
          // clear (bad shift, partial-write). Nuke it: free + reload
          // the model, then retry this exact call once.
          if (!retried && _decodeFailStreak >= 2 && _lastModelPath != null) {
            retried = true;
            _decodeFailStreak = 0;
            if (await _hardReloadGguf()) {
              // Nested retry: bypass the native gate (outer call holds
              // it until its own finish()).
              _nestedNativeCall = true;
              try {
                finish(await generate(
                prompt: prompt,
                conversationHistory: conversationHistory,
                systemPrompt: systemPrompt,
                modelName: modelName,
                maxTokens: maxTokens,
                temperature: temperature,
                topP: p,
                topK: k,
                repeatPenalty: r,
                imagePath: imagePath,
                audioPath: audioPath,
                onToken: onToken,
              ));
              } finally {
                _nestedNativeCall = false;
              }
              return;
            }
          }
          finish(
              'ERROR: Conversation grew past the model\'s context. I cleared it — send again (older turns may be trimmed).');
        } else {
          finish('ERROR: Generation failed — $error');
        }
      },
    );

    // Prefill timeout, scaled to FULL prompt size: the native prompt is
    // dominated by the system prompt + tools (~250-300 tokens even for a
    // one-word user message). Estimating from the user message alone kept
    // the timeout at ~61s while 1-thread prefill needs ~70s+ — the timer
    // fired mid-prefill, finish() stopped native, and every prompt died
    // with "Model did not respond" (healthy prefill murdered, no crash).
    var histChars = 0;
    try {
      final hist = conversationHistory;
      if (hist != null) {
        for (final m in hist) {
          histChars += (m['content'] ?? '').length;
        }
      }
    } catch (_) {}
    final estTokens =
        (systemPrompt.length + prompt.length + histChars) ~/ 4;
    var prefillSecs = 60 + estTokens ~/ 2;
    if (prefillSecs < 90) prefillSecs = 90;
    if (prefillSecs > 300) prefillSecs = 300;
    _idleTimer = Timer(Duration(seconds: prefillSecs), () {
      if (tokenCount == 0) {
        // Log the fire with its inputs: silent timeouts look exactly
        // like a dead engine in post-mortem logs.
        try {
          Get.find<AppLogService>().warning(
            '[Inference] Prefill timeout fired after ${prefillSecs}s with 0 tokens (promptEst=$estTokens) — stopping native.',
            category: LogCategory.model,
          );
        } catch (_) {}
        finish(
            'ERROR: Model did not respond. Try a smaller model or shorter conversation.');
      }
    });

    // Hard timeout (bounds a truly-hung native; slow-but-healthy runs
    // must fit: 512 reply tokens at ~2 tok/s on 1 thread ≈ 250s).
    Future.delayed(const Duration(seconds: 300), () {
      if (!completed) {
        final partial = buffer.toString();
        finish(partial.isEmpty ? 'ERROR: Generation timed out.' : partial);
      }
    });

    return await completer.future;
  }

}
