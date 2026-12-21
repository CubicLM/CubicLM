part of '../hive_service.dart';

extension HiveServiceSessions on HiveService {
  // ─── Chat Sessions ─────────────────────────────

  List<Map<dynamic, dynamic>> getAllSessions() {
    try {
      if (!_isBoxUsable(_sessionsBox)) return [];
      return _sessionsBox.values
          .map((v) => Map<dynamic, dynamic>.from(v))
          .toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSession(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_sessionsBox)) return;
      await _sessionsBox.put(id, data);
      if (_sessionsBox.length > HiveService.maxSessions) {
        await _evictOldSessions();
      }
    } on HiveError {
      // Box closed - data will persist on next launch.
    } catch (_) {}
  }

  Future<void> _evictOldSessions() async {
    try {
      final rows = <Map<String, dynamic>>[];
      for (final k in _sessionsBox.keys) {
        final v = _sessionsBox.get(k);
        if (v is Map) {
          rows.add({
            'id': k.toString(),
            'pinned': v['pinned'] == true,
            'updatedAt': DateTime.tryParse(v['updatedAt']?.toString() ?? '')
                    ?.millisecondsSinceEpoch ??
                0,
          });
        }
      }
      rows.sort((a, b) => (a['updatedAt'] as int)
          .compareTo(b['updatedAt'] as int));
      var excess = rows.length - HiveService.maxSessions;
      for (final r in rows) {
        if (excess <= 0) break;
        if (r['pinned'] as bool) continue;
        // deleteSession removes the session row + all its messages/files.
        await deleteSession(r['id'] as String);
        excess--;
      }
    } catch (_) {}
  }

  Future<void> deleteSession(String id) async {
    try {
      if (_isBoxUsable(_sessionsBox)) await _sessionsBox.delete(id);
    } on HiveError {
      // Box closed — session data will persist on next launch.
    } catch (_) {}
    // Delete all messages for this session (prefix-aware + file cleanup)
    try {
      if (!_isBoxUsable(_messagesBox)) return;
      final prefix = '$id/';
      final keysToDelete = <dynamic>[];
      for (final k
          in _messagesBox.keys.where((k) => k.toString().startsWith(prefix)).toList()) {
        final msg = _messagesBox.get(k);
        if (msg is Map) _deleteImageFile(msg['imagePath'] as String?);
        keysToDelete.add(k);
      }
      for (var key in _messagesBox.keys) {
        if (key.toString().contains('/')) continue;
        final msg = _messagesBox.get(key);
        if (msg is Map && msg['chatId'] == id) {
          _deleteImageFile(msg['imagePath'] as String?);
          keysToDelete.add(key);
        }
      }
      await _messagesBox.deleteAll(keysToDelete);
    } on HiveError {
      // Box closed — orphaned messages will be ignored on next launch.
    } catch (_) {}
  }

}
