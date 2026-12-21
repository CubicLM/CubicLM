part of '../chat_controller.dart';

extension ChatControllerPostTurn on ChatController {
  /// Learns durable user facts from a user turn into ROM-backed
  /// MemoryService — model-free heuristics (no extra generation, safe
  /// on 1GB-RAM devices). Deduplicates both ways, max 2 per turn.
  /// Review/delete anytime on the Memory page.
  Future<void> _extractMemories(String userMsg, String aiMsg) async {
    try {
      if (!Get.isRegistered<MemoryService>()) return;
      final mem = Get.find<MemoryService>();
      if (!mem.isEnabled.value) return;
      final cands = extractFacts(userMsg);
      if (cands.isEmpty) return;
      final existing =
          mem.getAllMemories().map((e) => e.toLowerCase()).toList();
      var added = 0;
      for (final c in cands) {
        if (added >= 2) break;
        final lc = c.toLowerCase();
        if (existing.any((e) => e.contains(lc) || lc.contains(e))) {
          continue;
        }
        await mem.replaceTopic(factTopic(c), c);
        existing.add(lc);
        added++;
      }
    } catch (_) {}
  }

  Future<void> _generateSuggestions(String lastAnswer) async {
    if (lastAnswer.isEmpty || lastAnswer.startsWith('[IMAGE_BASE64]')) return;
    // Never spend a background generation on an error reply: besides
    // wasting a slow prefill, it fires while the failed call's native
    // loop may still be unwinding (observed overlap → SIGSEGV).
    if (lastAnswer.startsWith('ERROR')) return;
    
    try {
      final cloud = Get.find<CloudService>();
      final inference = Get.find<InferenceService>();
      final settings = Get.find<SettingsController>();
      final mode = settings.inferenceMode.value;

      final prompt = "Based on this AI response, suggest 3 extremely short and natural follow-up questions the user might ask next. "
          "Return ONLY a JSON list of strings, e.g. [\"Question 1\", \"Question 2\"]. No preamble.\n\n"
          "Response: ${lastAnswer.length > 500 ? lastAnswer.substring(0, 500) : lastAnswer}";

      String raw;
      if (mode == 'cloud') {
        raw = await cloud.sendMessage(
          messages: [{'role': 'user', 'content': prompt}],
          maxTokens: 100,
          includeTools: false,
        );
      } else {
        if (!inference.isModelLoaded.value) return;
        if (!await _bgGenAllowed()) return;
        raw = await inference.generate(
          prompt: prompt,
          source: 'suggestions',
          systemPrompt: AppConstants.lightSystemPrompt,
        );
      }

      final jsonMatch = RegExp(r'\[.*\]').firstMatch(raw);
      if (jsonMatch != null) {
        final List<dynamic> list = jsonDecode(jsonMatch.group(0)!);
        final suggestions = list.map((e) => e.toString()).toList();

        if (messages.isNotEmpty && messages.last.role == 'assistant') {
          // Clear suggestions from all older assistant messages so only
          // the latest reply keeps chips (old chips disappear once the
          // user taps one / next turn starts).
          for (var j = 0; j < messages.length - 1; j++) {
            if (messages[j].suggestions != null &&
                messages[j].suggestions!.isNotEmpty) {
              final cleared = messages[j].copyWithSuggestions(null);
              messages[j] = cleared;
              await _hive.saveMessage(cleared.id, cleared.toMap());
            }
          }
          final last = messages.last;
          final updated = last.copyWithSuggestions(suggestions);
          messages[messages.length - 1] = updated;
          await _hive.saveMessage(updated.id, updated.toMap());
        }
      }
    } catch (_) {}
  }
}
