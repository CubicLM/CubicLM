part of '../hive_service.dart';

extension HiveServiceImages on HiveService {
  // ─── Image History (Gallery) ─────────────────

  List<Map<dynamic, dynamic>> getAllImageHistory() {
    try {
      if (!_isBoxUsable(_imageHistoryBox)) return [];
      final list = _imageHistoryBox.values
          .map((v) => Map<dynamic, dynamic>.from(v as Map))
          .toList();
      list.sort((a, b) {
        final at = (a['timestampMs'] as num?)?.toInt() ?? 0;
        final bt = (b['timestampMs'] as num?)?.toInt() ?? 0;
        return bt.compareTo(at);
      });
      return list;
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveImageHistory(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_imageHistoryBox)) return;
      await _imageHistoryBox.put(id, data);
      // Cap growth: evict oldest beyond 200 (files deleted with rows).
      if (_imageHistoryBox.length > HiveService.maxImageHistory) {
        final stamps = <String, int>{};
        for (final k in _imageHistoryBox.keys) {
          final v = _imageHistoryBox.get(k);
          if (v is Map) {
            stamps[k.toString()] =
                (v['timestampMs'] as num?)?.toInt() ?? 0;
          }
        }
        final oldest = stamps.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        for (var i = 0; i < oldest.length - HiveService.maxImageHistory; i++) {
          await deleteImageHistory(oldest[i].key);
        }
      }
    } on HiveError {
      // gallery write failures are non-fatal
    } catch (_) {}
  }

  Future<void> deleteImageHistory(String id) async {
    try {
      if (!_isBoxUsable(_imageHistoryBox)) return;
      final existing = _imageHistoryBox.get(id);
      if (existing is Map) _deleteImageFile(existing['path'] as String?);
      await _imageHistoryBox.delete(id);
    } on HiveError {
      // gallery delete failures are non-fatal
    } catch (_) {}
  }

  Future<void> clearImageHistory() async {
    try {
      if (!_isBoxUsable(_imageHistoryBox)) return;
      for (final v in _imageHistoryBox.values) {
        if (v is Map) _deleteImageFile(v['path'] as String?);
      }
      await _imageHistoryBox.clear();
    } on HiveError {
      // gallery clear failures are non-fatal
    } catch (_) {}
  }

  void _deleteImageFile(String? path) {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

}
