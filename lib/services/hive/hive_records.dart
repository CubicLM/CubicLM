part of '../hive_service.dart';

extension HiveServiceRecords on HiveService {
  // ─── Tasks ─────────────────────────────────────

  List<Map<dynamic, dynamic>> getAllTasks() {
    try {
      if (!_isBoxUsable(_tasksBox)) return [];
      return _tasksBox.values.map((v) => Map<dynamic, dynamic>.from(v)).toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTask(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_tasksBox)) return;
      await _tasksBox.put(id, data);
    } on HiveError {
      // Box closed — task will persist on next launch.
    } catch (_) {}
  }

  Future<void> deleteTask(String id) async {
    try {
      if (!_isBoxUsable(_tasksBox)) return;
      await _tasksBox.delete(id);
    } on HiveError {
      // Box closed — task will persist on next launch.
    } catch (_) {}
  }

  // ─── Projects ────────────────────────────────────

  List<Map<dynamic, dynamic>> getAllProjects() {
    try {
      if (!_isBoxUsable(_projectsBox)) return [];
      return _projectsBox.values.map((v) => Map<dynamic, dynamic>.from(v)).toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveProject(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_projectsBox)) return;
      await _projectsBox.put(id, data);
    } on HiveError {
      // Box closed — project will persist on next launch.
    } catch (_) {}
  }

  Future<void> deleteProject(String id) async {
    try {
      if (!_isBoxUsable(_projectsBox)) return;
      await _projectsBox.delete(id);
    } on HiveError {
      // Box closed — project will persist on next launch.
    } catch (_) {}
  }

  // ─── Folders ────────────────────────────────────

  List<Map<dynamic, dynamic>> getAllFolders() {
    try {
      if (!_isBoxUsable(_foldersBox)) return [];
      return _foldersBox.values.map((v) => Map<dynamic, dynamic>.from(v)).toList();
    } on HiveError {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFolder(String id, Map<String, dynamic> data) async {
    try {
      if (!_isBoxUsable(_foldersBox)) return;
      await _foldersBox.put(id, data);
    } on HiveError {
      // Box closed — folder will persist on next launch.
    } catch (_) {}
  }

  Future<void> deleteFolder(String id) async {
    try {
      if (!_isBoxUsable(_foldersBox)) return;
      await _foldersBox.delete(id);
    } on HiveError {
      // Box closed — folder will persist on next launch.
    } catch (_) {}
  }

}
