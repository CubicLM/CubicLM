/// Follow-up suggestions for [ChatController]: after an assistant
/// reply completes, ask the configured model for 3 short follow-up
/// questions and attach them to that reply as suggestion chips.
///
/// Part of `chat_controller.dart` (same library) - shares its imports
/// and private members. Kept separate from post-turn memory/category
/// work so suggestion changes cannot disturb them (and vice versa).
/// Contains: _generateSuggestions(), _parseSuggestions()
part of '../chat_controller.dart';

extension ChatControllerSuggestions on ChatController {
  /// Generates follow-up chips for the reply identified by
  /// [targetMessageId] (falls back to the latest assistant message).
  /// Attach-by-id matters: the reply this was generated for may no
  /// longer be last by the time the (slow) suggestion call returns.
  Future<void> _generateSuggestions(String lastAnswer,
      {String? targetMessageId}) async {
    if (lastAnswer.isEmpty || lastAnswer.startsWith('[IMAGE_BASE64]')) {
      return;
    }
    // Never spend a background generation on an error reply: besides
    // wasting a slow prefill, it fires while the failed call's native
    // loop may still be unwinding (observed overlap → SIGSEGV).
    if (lastAnswer.startsWith('ERROR')) return;

    try {
      final cloud = Get.find<CloudService>();
      final inference = Get.find<InferenceService>();
      final settings = Get.find<SettingsController>();
      final mode = settings.inferenceMode.value;

      final prompt =
          "Based on this AI response, suggest 3 extremely short and natural follow-up questions the user might ask next. "
          "Return ONLY a JSON list of strings, e.g. [\"Question 1\", \"Question 2\"]. No preamble.\n\n"
          "Response: ${lastAnswer.length > 500 ? lastAnswer.substring(0, 500) : lastAnswer}";

      String raw;
      if (mode == 'cloud') {
        raw = await cloud.sendMessage(
          messages: [
            {'role': 'user', 'content': prompt}
          ],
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

      final suggestions = _parseSuggestions(raw);
      if (suggestions.isEmpty) return;

      var targetIdx = targetMessageId == null
          ? -1
          : messages.indexWhere((m) => m.id == targetMessageId);
      if (targetIdx < 0 &&
          messages.isNotEmpty &&
          messages.last.role == 'assistant') {
        targetIdx = messages.length - 1;
      }
      if (targetIdx < 0) return;

      // Clear suggestions from all other assistant messages so only
      // the latest reply keeps chips (old chips disappear once the
      // user taps one / next turn starts).
      for (var j = 0; j < messages.length; j++) {
        if (j == targetIdx) continue;
        if (messages[j].suggestions != null &&
            messages[j].suggestions!.isNotEmpty) {
          final cleared = messages[j].copyWithSuggestions(null);
          messages[j] = cleared;
          await _hive.saveMessage(cleared.id, cleared.toMap());
        }
      }
      final updated = messages[targetIdx].copyWithSuggestions(suggestions);
      messages[targetIdx] = updated;
      await _hive.saveMessage(updated.id, updated.toMap());
    } catch (_) {}
  }

  /// Tolerant suggestion parsing: strict JSON list first, then quoted
  /// strings inside brackets, then plain short lines. Small/local
  /// models often add a preamble, trailing commas, or no brackets at
  /// all — chips should still appear in those cases.
  List<String> _parseSuggestions(String raw) {
    final start = raw.indexOf('[');
    final end = raw.lastIndexOf(']');
    if (start >= 0 && end > start) {
      final slice = raw.substring(start, end + 1);
      try {
        final list = jsonDecode(slice) as List;
        final out = list
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .take(3)
            .toList();
        if (out.isNotEmpty) return out;
      } catch (_) {
        final quoted = RegExp(r'"([^"]+)"')
            .allMatches(slice)
            .map((m) => m.group(1)!.trim())
            .where((s) => s.isNotEmpty)
            .take(3)
            .toList();
        if (quoted.isNotEmpty) return quoted;
      }
    }
    final lines = raw
        .split('\n')
        .map((l) => l
            .trim()
            .replaceAll(RegExp(r'^[-*•\d]+[.\)\:\s]*'), '')
            .replaceAll('"', '')
            .trim())
        .where((s) => s.length >= 8 && s.length <= 90)
        .take(3)
        .toList();
    return lines;
  }
}
