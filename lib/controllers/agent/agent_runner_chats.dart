part of '../agent_runner_controller.dart';

extension AgentRunnerChats on AgentRunnerController {
  /// Load chats for a scope; guarantees at least one (fresh) chat.
  Future<void> loadChatsFor(String? pid) async {
    final ws = _ws;
    final scope = AgentRunnerController.chatScope(pid);
    List<AgentChat> loaded = [];
    try {
      if (ws != null) {
        loaded = await ws.loadChats(scope);
        await ws.pruneEmptyProjects();
      }
    } catch (_) {}
    chats.assignAll(loaded);
    if (loaded.isEmpty) {
      await newChat(silent: true);
    } else {
      _showChat(loaded.first);
    }
  }

  /// Start a fresh chat (keeps the composer; clears trace display).
  Future<void> newChat({bool silent = false}) async {
    if (running.value) return;
    await _persistCurrentChat();
    final chat = AgentChat(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: 'New chat',
      prompt: '',
      answer: '',
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    );
    chats.insert(0, chat);
    activeChatId.value = chat.id;
    events.clear();
    answer.value = '';
    checkpointId.value = null;
    error.value = null;
    changedFiles.clear();
    _diff = const FileDiff();
    await _saveChats();
    if (!silent) {
      _notify('New chat', 'Previous chats stay in the switcher.');
    }
  }

  void _notify(String title, String message) {
    if (Get.overlayContext == null && Get.context == null) return;
    try {
      AppSnackbar.showTop(title, message);
    } catch (_) {}
  }

  /// Load a saved chat into the composer + trace display.
  Future<void> selectChat(String id) async {
    if (running.value) return;
    await _persistCurrentChat();
    final i = chats.indexWhere((c) => c.id == id);
    if (i < 0) return;
    _showChat(chats[i]);
  }

  /// Render one chat's saved turns (no persistence side effects).
  void _showChat(AgentChat chat) {
    activeChatId.value = chat.id;
    prompt.value = chat.prompt;
    answer.value = chat.answer;
    if (chat.history.isEmpty && chat.answer.trim().isNotEmpty) {
      chat.history = AgentChat.capHistory([
        {'role': 'user', 'content': chat.prompt},
        {'role': 'assistant', 'content': chat.answer},
      ]);
    }
    events.clear();
    for (final raw in chat.events) {
      final event = AgentRunnerController._eventFromMap(raw);
      if (event != null) events.add(event);
    }
    if (events.isEmpty && chat.answer.isNotEmpty) {
      events.add(AgentEvent.text(chat.answer));
    }
    changedFiles.clear();
    _diff = const FileDiff();
    checkpointId.value = null;
    error.value = null;
  }

  /// Delete a chat (keeps at least one fresh chat around).
  Future<void> deleteChat(String id) async {
    if (running.value) return;
    chats.removeWhere((c) => c.id == id);
    if (activeChatId.value == id) activeChatId.value = null;
    if (chats.isEmpty) {
      await newChat(silent: true);
    } else if (activeChatId.value == null) {
      _showChat(chats.first);
    }
    await _saveChats();
  }

  /// Persist the active chat's prompt + answer (called when a run ends
  /// and when leaving a chat). No-op for empty composers.
  Future<void> _persistCurrentChat({
    List<Map<String, dynamic>>? history,
  }) async {
    try {
      final text = prompt.value.trim();
      if (text.isEmpty) return;
      final ws = _ws;
      if (ws == null) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      final i = chats.indexWhere((c) => c.id == activeChatId.value);
      if (i < 0) return;
      final chat = chats[i];
      chat.prompt = text;
      chat.answer = answer.value;
      chat.updatedMs = now;
      chat.events = [
        for (final event in events)
          if (event.kind != AgentEventKind.toolStarted)
            AgentRunnerController._eventToMap(event),
      ];
      if (history != null) {
        chat.history = AgentChat.capHistory(history);
      } else if (chat.history.isEmpty && chat.answer.trim().isNotEmpty) {
        // Backward compatibility: older chats stored only prompt+answer.
        chat.history = AgentChat.capHistory([
          {'role': 'user', 'content': text},
          {'role': 'assistant', 'content': chat.answer},
        ]);
      }
      if (chat.title == 'New chat') {
        chat.title = AgentChat.autoTitle(text);
      }
      chats[i] = chat;
      chats.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
      await _saveChats();
    } catch (_) {}
  }


  Future<void> _saveChats() async {
    try {
      await _ws?.saveChats(AgentRunnerController.chatScope(projectId.value), chats.toList());
    } catch (_) {}
  }

}
