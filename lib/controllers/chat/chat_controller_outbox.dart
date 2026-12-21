part of '../chat_controller.dart';

extension ChatControllerOutbox on ChatController {
  Future<bool> _enqueueOutbox({
    required String prompt,
    String? imagePath,
    String? fileType,
    String? filePath,
  }) async {
    try {
      if (imagePath != null && imagePath.isNotEmpty) return false;
      final raw = _hive
              .getSetting<List>(AppConstants.keyChatOutbox, defaultValue: []) ??
          [];
      final list = raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      list.add({
        'chatId': currentSessionId.value,
        'prompt': prompt,
        'fileType': fileType,
        'filePath': filePath,
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
      while (list.length > 20) {
        list.removeAt(0);
      }
      await _hive.setSetting(AppConstants.keyChatOutbox, list);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _flushOutbox() async {
    if (_flushingOutbox) return;
    final backoff = _outboxBackoffUntil;
    if (backoff != null && DateTime.now().isBefore(backoff)) return;
    _flushingOutbox = true;
    try {
      final raw = _hive
              .getSetting<List>(AppConstants.keyChatOutbox, defaultValue: []) ??
          [];
      var list = raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      final mine =
          list.where((e) => e['chatId'] == currentSessionId.value).toList();
      for (final e in mine) {
        list.remove(e);
        await _hive.setSetting(AppConstants.keyChatOutbox, list);
        final ok = await _generateAIResponse(
          prompt: (e['prompt'] ?? '').toString(),
          fileType: e['fileType']?.toString(),
          filePath: e['filePath']?.toString(),
        );
        if (!ok) {
          _outboxBackoffUntil = DateTime.now().add(const Duration(minutes: 2));
          return;
        }
      }
    } catch (_) {
    } finally {
      _flushingOutbox = false;
    }
  }
}
