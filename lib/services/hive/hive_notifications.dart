part of '../hive_service.dart';

extension HiveServiceNotifications on HiveService {
  // ─── Notifications ───────────────────────────────

  List<Map<dynamic, dynamic>> getAllNotifications() {
    try {
      if (!_isBoxUsable(_notificationsBox)) return [];
      return _notificationsBox.values
          .map((v) => Map<dynamic, dynamic>.from(v))
          .toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNotification(
      String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_notificationsBox)) return;
      await _notificationsBox.put(id, data);
    } on HiveError {
      // Box closed — notification will persist on next launch.
    } catch (_) {}
  }

  Future<void> deleteNotification(String id) async {
    try {
      if (!_isBoxUsable(_notificationsBox)) return;
      await _notificationsBox.delete(id);
    } on HiveError {
      // Box closed — notification will persist on next launch.
    } catch (_) {}
  }

  Future<void> clearAllNotifications() async {
    try {
      if (!_isBoxUsable(_notificationsBox)) return;
      await _notificationsBox.clear();
    } on HiveError {
      // Box closed — notifications will persist on next launch.
    } catch (_) {}
  }

}
