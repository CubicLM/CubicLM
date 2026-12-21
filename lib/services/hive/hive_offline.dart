part of '../hive_service.dart';

extension HiveServiceOffline on HiveService {
  // ─── Offline Pages ─────────────────────────────

  List<Map<dynamic, dynamic>> getAllOfflinePages() {
    try {
      if (!_isBoxUsable(_offlinePagesBox)) return [];
      final list = _offlinePagesBox.values
          .map((v) => Map<dynamic, dynamic>.from(v as Map))
          .toList();
      list.sort((a, b) {
        final at = (a['savedAtMs'] as num?)?.toInt() ?? 0;
        final bt = (b['savedAtMs'] as num?)?.toInt() ?? 0;
        return bt.compareTo(at); // Newest first
      });
      return list;
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOfflinePage(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_offlinePagesBox)) return;
      await _offlinePagesBox.put(id, data);
    } on HiveError {
      // Ignore
    } catch (_) {}
  }

  Future<void> deleteOfflinePage(String id) async {
    try {
      if (!_isBoxUsable(_offlinePagesBox)) return;
      final existing = _offlinePagesBox.get(id);
      if (existing is Map) {
        final path = existing['path'] as String?;
        if (path != null && path.isNotEmpty) {
          try {
            final f = File(path);
            if (f.existsSync()) f.deleteSync();
          } catch (_) {}
        }
      }
      await _offlinePagesBox.delete(id);
    } on HiveError {
      // Ignore
    } catch (_) {}
  }

}
