/// Message actions for [ChatController]: edit a user message (with
/// revision history), navigate revisions, regenerate a reply, and
/// branch the conversation into a new chat from any message.
///
/// Part of chat_controller.dart (same library) - shares its imports
/// and private members. Kept separate from message-list operations
/// so edits here cannot disturb selection/pin/compare code.
/// Contains: editMessage(), navigateRevision(), regenerateFromMessage(),
///   branchNewChat()
part of '../chat_controller.dart';

extension ChatControllerMessageActions on ChatController {
  void editMessage(ChatMessage msg, String newContent) {
    if (isLoading.value || isStreaming.value) return;
    if (msg.role != 'user') return;
    final idx = messages.indexWhere((m) => m.id == msg.id);
    if (idx < 0) return;

    textController.clear();
    inputText.value = '';

    String? currentAssistantResponse;
    if (idx + 1 < messages.length && messages[idx + 1].role == 'assistant') {
      currentAssistantResponse = messages[idx + 1].content;
    }

    final allRevisions = List<Map<String, dynamic>>.from(msg.revisions ?? []);

    if (allRevisions.isEmpty) {
      allRevisions.add({
        'content': msg.content,
        'response': currentAssistantResponse,
      });
    } else {
      allRevisions[msg.revisionIndex] = {
        'content': msg.content,
        'response': currentAssistantResponse,
      };
    }

    allRevisions.add({
      'content': newContent,
      'response': null,
    });

    if (idx + 1 < messages.length && messages[idx + 1].role == 'assistant') {
      _hive.deleteMessage(messages[idx + 1].id);
      messages.removeAt(idx + 1);
    }

    final updated = ChatMessage(
      id: msg.id,
      chatId: msg.chatId,
      role: msg.role,
      content: newContent,
      imageBase64: msg.imageBase64,
      imagePath: msg.imagePath,
      fileName: msg.fileName,
      fileContent: msg.fileContent,
      filePath: msg.filePath,
      fileType: msg.fileType,
      fileSize: msg.fileSize,
      timestamp: msg.timestamp,
      revisions: allRevisions,
      revisionIndex: allRevisions.length - 1,
    );
    messages[idx] = updated;
    _hive.saveMessage(updated.id, updated.toMap());

    _generateAIResponse(
      prompt: newContent,
      imagePath: msg.imagePath,
      imgBase64: msg.imageBase64,
      fileType: msg.fileType,
      filePath: msg.filePath,
      insertAt: idx + 1,
    );
  }

  void navigateRevision(ChatMessage msg, int direction) {
    final revisions = msg.revisions;
    if (revisions == null || revisions.isEmpty) return;

    final targetIdx = msg.revisionIndex + direction;
    if (targetIdx < 0 || targetIdx >= revisions.length) return;

    var msgIdx = messages.indexWhere((m) => m.id == msg.id);
    if (msgIdx < 0) return;
    if (msgIdx == 0 && hasOlderMessages.value) {
      unawaited(loadOlderMessages().then((_) {
        navigateRevision(msg, direction);
      }));
      return;
    }

    String? currentResponse;
    if (msgIdx + 1 < messages.length &&
        messages[msgIdx + 1].role == 'assistant') {
      currentResponse = messages[msgIdx + 1].content;
    }

    final updatedRevisions = List<Map<String, dynamic>>.from(revisions);
    updatedRevisions[msg.revisionIndex] = {
      'content': msg.content,
      'response': currentResponse,
    };

    final targetRevision = updatedRevisions[targetIdx];
    final targetContent = targetRevision['content'] as String;
    final targetResponse = targetRevision['response'] as String?;

    final updatedUser = ChatMessage(
      id: msg.id,
      chatId: msg.chatId,
      role: msg.role,
      content: targetContent,
      imageBase64: msg.imageBase64,
      imagePath: msg.imagePath,
      fileName: msg.fileName,
      fileContent: msg.fileContent,
      filePath: msg.filePath,
      fileType: msg.fileType,
      fileSize: msg.fileSize,
      timestamp: msg.timestamp,
      revisions: updatedRevisions,
      revisionIndex: targetIdx,
    );
    messages[msgIdx] = updatedUser;
    _hive.saveMessage(updatedUser.id, updatedUser.toMap());

    if (msgIdx + 1 < messages.length &&
        messages[msgIdx + 1].role == 'assistant') {
      if (targetResponse != null) {
        final oldAssistant = messages[msgIdx + 1];
        final updatedAssistant = ChatMessage(
          id: oldAssistant.id,
          chatId: oldAssistant.chatId,
          role: oldAssistant.role,
          content: targetResponse,
          imageBase64: oldAssistant.imageBase64,
          imagePath: oldAssistant.imagePath,
          tokensPerSec: oldAssistant.tokensPerSec,
          thoughtDurationSeconds: oldAssistant.thoughtDurationSeconds,
          timestamp: oldAssistant.timestamp,
        );
        messages[msgIdx + 1] = updatedAssistant;
        unawaited(_hive.saveMessage(updatedAssistant.id, updatedAssistant.toMap()));
      } else {
        _hive.deleteMessage(messages[msgIdx + 1].id);
        messages.removeAt(msgIdx + 1);
      }
    } else if (targetResponse != null) {
      final aiMsg = ChatMessage(
        id: _uuid.v4(),
        chatId: msg.chatId,
        role: 'assistant',
        content: targetResponse,
      );
      messages.insert(msgIdx + 1, aiMsg);
      _hive.saveMessage(aiMsg.id, aiMsg.toMap());
    }

    messages.refresh();
  }

  void regenerateFromMessage(ChatMessage msg) {
    if (isLoading.value || isStreaming.value) return;
    var idx = messages.indexWhere((m) => m.id == msg.id);
    if (idx < 0) return;

    // Find the nearest preceding user message. Error/duplicate
    // assistant replies (e.g. a saved network-error message followed
    // by a successful retry reply) can sit between the user prompt
    // and this reply, so the immediate predecessor is not reliable.
    var userIdx = idx - 1;
    while (userIdx >= 0 && messages[userIdx].role != 'user') {
      userIdx--;
    }
    if (userIdx < 0) {
      if (hasOlderMessages.value) {
        unawaited(loadOlderMessages().then((_) {
          regenerateFromMessage(msg);
        }));
      }
      return;
    }
    final userMsg = messages[userIdx];

    textController.clear();
    inputText.value = '';

    _hive.deleteMessage(msg.id);
    messages.removeAt(idx);

    _scrollToBottom(force: true);

    _generateAIResponse(
      prompt: userMsg.content,
      imagePath: userMsg.imagePath,
      imgBase64: userMsg.imageBase64,
      fileType: userMsg.fileType,
      filePath: userMsg.filePath,
      insertAt: idx,
    );
  }

  void branchNewChat(ChatMessage msg) {
    if (isLoading.value || isStreaming.value) return;
    final idx = messages.indexWhere((m) => m.id == msg.id);
    if (idx < 0) return;

    final stored = _hive.getMessagesForChat(msg.chatId);
    final cutoff = msg.timestamp;
    final historyToCopy = stored.map((m) => ChatMessage.fromMap(m)).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    historyToCopy.retainWhere((m) =>
        m.id != msg.id &&
        !m.timestamp.isAfter(cutoff) &&
        (m.role == 'user' || m.role == 'assistant'));

    createNewChat();

    // Branch provenance: name the new chat after its source and the
    // message it branched from, and remember the source so the chat
    // page can show a tappable "branched from …" banner back to it.
    final sourceTitle =
        sessions.firstWhereOrNull((s) => s.id == msg.chatId)?.title ?? 'Chat';
    final snippet = msg.content
        .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final shortSnippet =
        snippet.length > 42 ? '${snippet.substring(0, 42)}…' : snippet;
    final baseTitle =
        (sourceTitle.isEmpty || sourceTitle == 'New Chat')
            ? 'Branch'
            : sourceTitle;
    var branchTitle =
        shortSnippet.isEmpty ? baseTitle : '$baseTitle · $shortSnippet';
    if (branchTitle.length > 70) {
      branchTitle = branchTitle.substring(0, 70);
    }
    final newIdx =
        sessions.indexWhere((s) => s.id == currentSessionId.value);
    if (newIdx >= 0) {
      sessions[newIdx] = sessions[newIdx].copyWith(
        title: branchTitle,
        branchedFromId: msg.chatId,
        branchedFromTitle: sourceTitle,
        branchedFromSnippet: shortSnippet,
      );
      sessions.refresh();
      _hive.saveSession(currentSessionId.value, sessions[newIdx].toMap());
    }

    for (final m in historyToCopy) {
      final copied = ChatMessage(
        id: _uuid.v4(),
        chatId: currentSessionId.value,
        role: m.role,
        content: m.content,
        imageBase64: m.imageBase64,
        imagePath: m.imagePath,
        fileName: m.fileName,
        fileContent: m.fileContent,
        filePath: m.filePath,
        fileType: m.fileType,
        fileSize: m.fileSize,
        tokensPerSec: m.tokensPerSec,
        thoughtDurationSeconds: m.thoughtDurationSeconds,
        timestamp: m.timestamp,
      );
      _hive.saveMessage(copied.id, copied.toMap());
      messages.add(copied);
    }
    _scrollToBottom(force: true);
  }

}
