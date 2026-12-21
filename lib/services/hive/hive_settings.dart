part of '../hive_service.dart';

extension HiveServiceSettings on HiveService {
  // ─── Settings helpers ───────────────────────────

  /// All raw settings entries (for settings-only export).
  Map<String, dynamic> getAllSettingsRaw() {
    try {
      if (!_isBoxUsable(_settingsBox)) return {};
      final out = <String, dynamic>{};
      for (final k in _settingsBox.keys) {
        out[k.toString()] = _settingsBox.get(k);
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  T? getSetting<T>(String key, {T? defaultValue}) {    try {
      if (!_isBoxUsable(_settingsBox)) return defaultValue;
      return _settingsBox.get(key, defaultValue: defaultValue) as T?;
    } on HiveError {
      return defaultValue;
    } catch (_) {
      return defaultValue;
    }
  }

  Future<void> setSetting(String key, dynamic value) async {
    try {
      if (!_isBoxUsable(_settingsBox)) return;
      await _settingsBox.put(key, value);
    } on HiveError {
      // Ignore — box closed, will be reopened on next launch.
    } catch (_) {}
  }

  Future<void> deleteSetting(String key) async {
    try {
      if (!_isBoxUsable(_settingsBox)) return;
      await _settingsBox.delete(key);
    } on HiveError {
      // Box closed — will be reopened on next launch.
    } catch (_) {}
  }

}
