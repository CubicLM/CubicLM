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

      Future<String> askOnce(bool retry) async {
        final prompt =
            "Based on this AI response, suggest 3 extremely short and natural follow-up questions the user might ask next. "
            "Return ONLY a JSON list of strings, e.g. [\"Question 1\", \"Question 2\"]. No preamble, no reasoning.\n\n"
            "Response: ${lastAnswer.length > 500 ? lastAnswer.substring(0, 500) : lastAnswer}";
        if (mode == 'cloud') {
          return cloud.sendMessage(
            messages: [
              {'role': 'user', 'content': prompt}
            ],
            // Thinking models burn tokens on <think> blocks before the
            // answer; 100 was too small and truncated the JSON list.
            maxTokens: 300,
            temperature: retry ? 0.3 : 0.6,
            includeTools: false,
          );
        }
        if (!inference.isModelLoaded.value) return '';
        if (!await _bgGenAllowed()) return '';
        return inference.generate(
          prompt: prompt,
          source: 'suggestions',
          systemPrompt: AppConstants.lightSystemPrompt,
          temperatureOverride: retry ? 0.3 : 0.6,
          maxTokensOverride: 300,
        );
      }

      var raw = await askOnce(false);
      var suggestions = _parseSuggestions(raw);
      if (suggestions.isEmpty) {
        // One stricter retry: small/thinking models often return
        // reasoning-only or truncated output on the first attempt.
        raw = await askOnce(true);
        suggestions = _parseSuggestions(raw);
      }
      if (Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().info(
            'Suggestions: raw=${raw.length} chars parsed=${suggestions.length}',
            category: LogCategory.chat);
      }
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
      messages.refresh();
    } catch (_) {}
  }

  /// Tolerant suggestion parsing: strict JSON list first, then quoted
  /// strings inside brackets, then quoted/line/comma fallbacks.
  /// Small/local models often add a preamble, burn the output on
  /// <think> reasoning, truncate the closing bracket, or return no
  /// brackets at all — chips should still appear in those cases.
  List<String> _parseSuggestions(String raw) {
    var text = raw
        .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), ' ')
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();
    if (text.isEmpty) return const [];

    final start = text.indexOf('[');
    final end = text.lastIndexOf(']');
    if (start >= 0 && end > start) {
      final slice = text.substring(start, end + 1);
      try {
        final list = jsonDecode(slice) as List;
        final out = list
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .take(3)
            .toList();
        if (out.isNotEmpty) return out;
      } catch (_) {
        final quoted = _quotedStrings(slice);
        if (quoted.isNotEmpty) return quoted;
      }
    }

    // Quoted strings anywhere (truncated JSON without closing bracket
    // still yields its complete quoted questions).
    final quoted = _quotedStrings(text);
    if (quoted.isNotEmpty) return quoted;

    // Line fallback, including a single comma-separated line.
    final lines = <String>[];
    for (final rawLine in text.split('\n')) {
      var line = rawLine
          .trim()
          .replaceAll(RegExp(r'^[-*•\d]+[.\)\:\s]*'), '')
          .trim();
      if (line.isEmpty) continue;
      // One-line comma list without quotes.
      final Iterable<String> parts = line.contains(',')
          ? line.split(',').map((p) => _cleanSuggestion(p)).where(
              (s) => s.length >= 8 && s.length <= 90)
          : const <String>[];
      if (parts.length >= 2) {
        lines.addAll(parts);
      } else {
        final cleaned = _cleanSuggestion(line);
        if (cleaned.length >= 8 && cleaned.length <= 90) {
          lines.add(cleaned);
        }
      }
      if (lines.length >= 3) break;
    }
    return lines.take(3).toList();
  }

  List<String> _quotedStrings(String text) {
    final seen = <String>{};
    final out = <String>[];
    for (final m in RegExp(r'"([^"]+)"').allMatches(text)) {
      final s = _cleanSuggestion(m.group(1)!);
      if (s.length < 8 || s.length > 90) continue;
      if (!seen.add(s.toLowerCase())) continue;
      out.add(s);
      if (out.length >= 3) break;
    }
    return out;
  }

  String _cleanSuggestion(String s) => s
      .trim()
      .replaceAll(RegExp(r'^[-*•\d]+[.\)\:\s]*'), '')
      .replaceAll('"', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
