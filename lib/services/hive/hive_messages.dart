part of '../hive_service.dart';

extension HiveServiceMessages on HiveService {
  // ─── Chat Messages ─────────────────────────────

  List<Map<dynamic, dynamic>> getMessagesForChat(String chatId) {
    try {
      if (!_isBoxUsable(_messagesBox)) return [];
      final prefix = '$chatId/';
      final out = <Map<dynamic, dynamic>>[];
      for (final k
          in _messagesBox.keys.where((k) => k.toString().startsWith(prefix))) {
        final v = _messagesBox.get(k);
        if (v is Map) out.add(Map<dynamic, dynamic>.from(v));
      }
      if (out.isEmpty) {
        for (final v in _messagesBox.values) {
          if (v is Map && v['chatId'] == chatId) {
            final id = v['id']?.toString() ?? '';
            if (id.isNotEmpty && !out.any((m) => m['id'] == id)) {
              out.add(Map<dynamic, dynamic>.from(v));
            }
          }
        }
      }
      return out;
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Paged variant: newest-first window of [limit] messages older than
  /// [beforeTimestampMs] (exclusive, null = latest). Returns ASC-sorted
  /// like the unpaged version so callers sort identically.
  List<Map<dynamic, dynamic>> getMessagesForChatPaged(
    String chatId, {
    int? limit,
    int? beforeTimestampMs,
  }) {
    final all = getMessagesForChat(chatId);
    if (limit == null && beforeTimestampMs == null) return all;
    final rows = <_TsRow>[];
    for (final m in all) {
      final ts = DateTime.tryParse(m['timestamp']?.toString() ?? '');
      final ms = ts?.millisecondsSinceEpoch ?? 0;
      if (beforeTimestampMs != null && ms >= beforeTimestampMs) continue;
      rows.add(_TsRow(ms, m));
    }
    rows.sort((a, b) => b.ms.compareTo(a.ms));
    final taken =
        limit == null ? rows : rows.take(limit).toList(growable: false);
    taken.sort((a, b) => a.ms.compareTo(b.ms));
    return taken.map((r) => r.map).toList(growable: false);
  }

  /// All messages across every chat (for backup/export).
  List<Map<dynamic, dynamic>> getAllMessagesRaw() {
    try {
      if (!_isBoxUsable(_messagesBox)) return [];
      return _messagesBox.values
          .whereType<Map>()
          .map((v) => Map<dynamic, dynamic>.from(v))
          .toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMessage(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_messagesBox)) return;
      final chatId = data['chatId']?.toString() ?? '';
      final key = chatId.isNotEmpty ? '$chatId/$id' : id;
      final toStore = Map<String, dynamic>.from(data);
      if (toStore['imageBase64'] is String &&
          (toStore['imageBase64'] as String).length > 8000 &&
          toStore['imagePath'] is String &&
          (toStore['imagePath'] as String).isNotEmpty) {
        toStore['imageBase64'] = null;
      }
      await _messagesBox.put(key, toStore);
    } on HiveError {
      // Box closed — message will persist on next launch.
    } catch (_) {}
  }

  Future<void> deleteMessage(String id) async {
    try {
      if (!_isBoxUsable(_messagesBox)) return;
      dynamic actualKey;
      if (_messagesBox.containsKey(id)) {
        actualKey = id;
      } else {
        for (final k in _messagesBox.keys) {
          if (k.toString().endsWith('/$id')) {
            actualKey = k;
            break;
          }
        }
      }
      if (actualKey != null) {
        final msg = _messagesBox.get(actualKey);
        if (msg is Map) _deleteImageFile(msg['imagePath'] as String?);
        await _messagesBox.delete(actualKey);
      }
    } on HiveError {
      // Box closed — message will persist on next launch.
    } catch (_) {}
  }

}
