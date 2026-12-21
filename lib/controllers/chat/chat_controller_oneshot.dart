part of '../chat_controller.dart';

extension ChatControllerOneshot on ChatController {
  /// Silent one-shot completion for background features (download file
  /// rename, page skim, theme palettes). Follows the same cloud/local
  /// dispatch as [_generateSuggestions] but never touches the visible
  /// session. Returns null when no engine is available or the call fails.
  /// Whether a non-essential background generation (suggestions,
  /// auto-categorize, silent one-shots) may run right now. False when
  /// the engine is busy (a turn is active — piling on risks the
  /// stop/start race that aborts the process) or free RAM is critical.
  /// Foreground user turns never consult this.
  Future<bool> _bgGenAllowed() async {
    try {
      if (Get.isRegistered<InferenceService>()) {
        if (Get.find<InferenceService>().isGenerating.value) return false;
      }
      if (Get.isRegistered<DeviceInfoService>()) {
        final free = Get.find<DeviceInfoService>().availableRamGB.value;
        if (free > 0 && free < 1.5) return false;
      }
      // Non-essential generations are the first thing to cut on a nearly
      // empty battery: they cost a full prefill for optional polish.
      try {
        final b = await PowerInfoService.getBattery(force: true);
        if (b != null && !b.charging && b.level >= 0 && b.level < 15) {
          return false;
        }
      } catch (_) {}
    } catch (_) {}
    return true;
  }

  Future<String?> askOnce(String prompt,
      {int maxTokens = 300, String source = 'browser'}) async {
    try {
      final cloud = Get.find<CloudService>();
      final inference = Get.find<InferenceService>();
      final settings = Get.find<SettingsController>();
      if (settings.inferenceMode.value == 'cloud') {
        final raw = await cloud.sendMessage(
          messages: [
            {'role': 'user', 'content': prompt}
          ],
          maxTokens: maxTokens,
          includeTools: false,
        );
        return raw.trim().isEmpty ? null : raw;
      }
      if (!inference.isModelLoaded.value) return null;
      if (!await _bgGenAllowed()) return null;
      // One-shot task prompts are self-contained: use the light system
      // prompt (~25 tok) instead of the full chat persona (~200 tok).
      // Same reason as _generateSuggestions — prefill dominates on-device
      // latency and these hold the native gate.
      final raw = await inference.generate(
        prompt: prompt,
        source: source,
        systemPrompt: AppConstants.lightSystemPrompt,
      );
      if (raw.startsWith('ERROR:') || raw.trim().isEmpty) return null;
      return raw;
    } catch (_) {
      return null;
    }
  }

  /// Posts [prompt] as a fresh visible turn: opens a new chat session,
  /// fills the composer, and streams the reply. Used by browser/AI
  /// features that hand off to the Chat tab.
  Future<void> askInNewChat(String prompt) async {
    createNewChat();
    withoutPasteWatch(() {
      textController.text = prompt;
    });
    inputText.value = prompt;
    await sendMessage();
  }

  Future<void> polishPrompt() async {
    final draft = textController.text.trim();
    if (draft.isEmpty) return;

    Get.snackbar('Polishing...', 'Rewriting your prompt for better results',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 1));

    final prompt =
        "You are a prompt engineering expert. Rewrite the following user prompt to be more clear, detailed, and effective for an LLM. "
        "Maintain the original intent. Return ONLY the improved prompt text, no conversational filler.\n\n"
        "Original Prompt: $draft";

    final polished = await askOnce(prompt, maxTokens: 500);
    if (polished != null && polished.trim().isNotEmpty) {
      withoutPasteWatch(() {
        textController.text = polished.trim();
      });
      inputText.value = textController.text;
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> autoCategorizeChat(String sessionId) async {
    final session = sessions.firstWhereOrNull((s) => s.id == sessionId);
    if (session == null || session.folderId != null) return;

    final firstMsg = messages.firstWhereOrNull((m) => m.role == 'user');
    if (firstMsg == null) return;

    final prompt = "Analyze this chat title and user query. Return ONLY a single-word general category (e.g. Coding, Writing, Math, Research, Social, Travel, Finance, Science, Health). No punctuation.\n\n"
        "Title: ${session.title}\n"
        "Query: ${firstMsg.content.substring(0, min(firstMsg.content.length, 200))}";

    final category = await askOnce(prompt, maxTokens: 10);
    if (category != null && category.trim().isNotEmpty) {
      final name = category.trim().replaceAll(RegExp(r'[^\w\s]'), '');
      if (name.length > 20) return;

      var folder = folders.firstWhereOrNull((f) => f.name.toLowerCase() == name.toLowerCase());
      if (folder == null) {
        createFolder(name);
        folder = folders.firstWhereOrNull((f) => f.name.toLowerCase() == name.toLowerCase());
      }
      
      if (folder != null) {
        addChatToFolder(sessionId, folder.id);
      }
    }
  }

  Future<void> smartOrganizeAll() async {
    Get.snackbar('Organizing...', 'AI is categorizing your chats', snackPosition: SnackPosition.BOTTOM);
    for (final s in sessions) {
      if (s.folderId == null && !s.archived && !s.hidden) {
        await autoCategorizeChat(s.id);
        await Future.delayed(const Duration(milliseconds: 500)); // Rate limit safety
      }
    }
    Get.snackbar('Organized', 'All chats have been grouped into folders.', snackPosition: SnackPosition.BOTTOM);
  }
}
