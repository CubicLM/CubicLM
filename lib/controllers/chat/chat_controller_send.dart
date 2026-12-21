part of '../chat_controller.dart';

extension ChatControllerSend on ChatController {
  Future<void> sendMessage() async {
    final text = textController.text.trim();
    final hasAttachment =
        selectedImagePath.value != null || selectedFileName.value != null;
    if (text.isEmpty && !hasAttachment) return;

    final fileName = selectedFileName.value;
    final fileContent = selectedFileContent.value;
    final filePath = selectedFilePath.value;
    final fileType = selectedFileType.value;
    final fileSize = selectedFileSize.value;
    final imagePath = selectedImagePath.value;
    final imageBase64 = selectedImageBase64.value;

    final visibleText =
        text.isEmpty ? _defaultAttachmentPrompt(fileType) : text;
    var effectiveText = (fileContent != null && fileContent.trim().isNotEmpty)
        ? '$visibleText\n\nAttached file: $fileName\n```text\n$fileContent\n```'
        : visibleText;

    if (mentionedFiles.isNotEmpty) {
      final mentionBuf = StringBuffer('\n\nReferenced Files Context:\n');
      for (final mf in mentionedFiles) {
        try {
          final f = File(mf);
          if (f.existsSync()) {
            final name = mf.split(Platform.pathSeparator).last;
            final content = await f.readAsString();
            mentionBuf.writeln('--- @$name ($mf) ---\n```\n$content\n```\n');
          }
        } catch (_) {}
      }
      effectiveText += mentionBuf.toString();
      mentionedFiles.clear();
    }

    if (currentSessionId.value.isEmpty) {
      createNewChat();
    }

    final userMsgId = _uuid.v4();
    String? persistedImagePath = imagePath;
    if (imagePath != null && !kIsWeb) {
      persistedImagePath = await _persistImageFile(imagePath, userMsgId);
    }

    final isBusy = isLoading.value || isStreaming.value;

    final userMsg = ChatMessage(
      id: userMsgId,
      chatId: currentSessionId.value,
      role: 'user',
      content: effectiveText,
      imageBase64: null,
      imagePath: persistedImagePath,
      fileName: fileName,
      fileContent: fileContent,
      filePath: filePath,
      fileType: fileType,
      fileSize: fileSize > 0 ? fileSize : null,
      isQueued: isBusy,
    );
    messages.add(userMsg);
    _hive.saveMessage(userMsg.id, userMsg.toMap());

    // Hide "Suggested next steps" on older bubbles immediately: the user
    // has moved on (tapped a chip or typed), so previous chips must vanish.
    // UI gating (showSuggestions only for last assistant msg) hides them
    // instantly; clearing persistence keeps it gone after restart.
    for (var j = 0; j < messages.length - 1; j++) {
      if (messages[j].suggestions != null &&
          messages[j].suggestions!.isNotEmpty) {
        final cleared = messages[j].copyWithSuggestions(null);
        messages[j] = cleared;
        unawaited(_hive.saveMessage(cleared.id, cleared.toMap()));
      }
    }

    textController.clear();
    inputText.value = '';
    clearImage(deleteFile: false);
    clearFile();
    clearAttachments();
    _scrollToBottom(force: true);

    if (isBusy) {
      pendingQueue.add({
        'prompt': effectiveText,
        'imagePath': imagePath,
        'imageBase64': imageBase64,
        'fileType': fileType,
        'filePath': filePath,
        'userMsgId': userMsgId,
      });
      return;
    }

    unawaited(HapticFeedback.lightImpact());

    String? imgBase64 = imageBase64;
    if (imgBase64 == null && imagePath != null && !kIsWeb) {
      try {
        imgBase64 =
            await compute(base64Encode, await File(imagePath).readAsBytes());
      } catch (_) {}
    }

    if (messages.where((m) => m.role == 'user').length == 1) {
      final title = visibleText.length > 40
          ? '${visibleText.substring(0, 40)}...'
          : visibleText;
      final session =
          sessions.firstWhere((s) => s.id == currentSessionId.value);
      final updated = session.copyWith(title: title, lastMessage: visibleText);
      _hive.saveSession(updated.id, updated.toMap());
      final idx = sessions.indexWhere((s) => s.id == updated.id);
      if (idx >= 0) sessions[idx] = updated;
    }

    await _flushOutbox();
    StatsService.tap(StatsService.eventChatSent);

    // Kill-proof breadcrumb at send time (not just generate time): if
    // the process dies anywhere after the tap — context build, recall,
    // native prefill — next boot reports it instead of silence.
    try {
      final head = effectiveText.length > 60
          ? '${effectiveText.substring(0, 60)}…'
          : effectiveText;
      await Get.find<AppLogService>()
          .setBreadcrumb('send-start', head.replaceAll('\n', ' '));
    } catch (_) {}

    await _generateAIResponse(
      prompt: effectiveText,
      imagePath: imagePath,
      imgBase64: imgBase64,
      fileType: fileType,
      filePath: filePath,
    );
  }

}
