import 'dart:io';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'app_storage.dart';
import 'cubicapp/cubicapp_templates.dart';
import 'hive_service.dart';

part 'agent_workspace/agent_workspace_checkpoints.dart';
part 'agent_workspace/agent_workspace_files.dart';
part 'agent_workspace/agent_workspace_models.dart';
part 'agent_workspace/agent_workspace_projects.dart';

class AgentWorkspaceService extends GetxService {
  static const _kProjects = 'agent_projects';
  static const maxFiles = 30;
  static const maxFileChars = 200000;
  static const maxTotalChars = 5000000;

  /// Import caps (disk copy, not model context). A real project can be
  /// large; the agent's generated-file writes stay text-sized, while
  /// imports may carry assets and archives.
  static const maxBinaryFileBytes = 32 * 1024 * 1024; // 32 MB / file
  static const maxProjectBytes = 1024 * 1024 * 1024; // 1 GB / project
  static const maxImportFiles = 5000;

  /// File-tree cap (Mobile-Harness parity: 2000 entries).
  static const maxListEntries = 10000;

  /// Viewer truncation (Mobile-Harness parity: 512 KB). Tools, checkpoints,
  /// fork, and export keep using full [readFile]; only UI display goes
  /// through [readFilePreview].
  static const maxPreviewChars = 512 * 1024;

  static const int maxCheckpoints = 20;

  /// Bytes of checkpoint snapshots kept per project. Old checkpoints are
  /// pruned once the newest set exceeds this, so importing a large repo
  /// cannot fill the phone with 20 full copies.
  static const int maxCheckpointBytes = 1024 * 1024 * 1024; // 1 GB
  static const _kCheckpoints = 'agent_checkpoints';

  final projects = <AgentProject>[].obs;

  Future<Directory> get _root async {
    // Unified layout: <docs>/CubicLM/CubicWeb Builder/agent_projects
    await AppStorage.ensureMigrated();
    final base = await AppStorage.cubicWebProjects();
    final root = Directory('${base.path}${Platform.pathSeparator}agent_projects');
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    return root;
  }

  /// Absolute location of this project's files (for UI path labels).
  Future<String> projectPathLabel(String projectId) async {
    final dir = await dirFor(projectId);
    return dir.path;
  }

  Future<AgentWorkspaceService> init() async {
    loadProjects();
    return this;
  }

  void loadProjects() {
    try {
      final raw = Get.find<HiveService>().getSetting<List>(_kProjects);
      final list = (raw ?? [])
          .whereType<Map>()
          .map(AgentProject.fromMap)
          .where((p) => p.id.isNotEmpty)
          .toList();
      list.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
      projects.assignAll(list);
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await Get.find<HiveService>().setSetting(
          _kProjects, projects.map((p) => p.toMap()).toList());
    } catch (_) {}
  }

  /// Jail + normalize a project-relative path. '' = reject.
  static String sanitize(String raw) {
    var p = raw.trim().replaceAll('\\', '/');
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    final parts = <String>[];
    for (final seg in p.split('/')) {
      final s = seg.trim();
      if (s.isEmpty || s == '.' || s == '..') continue;
      parts.add(s);
    }
    if (parts.isEmpty) return '';
    final joined = parts.join('/');
    if (joined.length > 160) return '';
    return joined;
  }

  Future<Directory> dirFor(String projectId) async {
    final root = await _root;
    return Directory('${root.path}/$projectId');
  }

}
