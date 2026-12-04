/// CubicLM Agentic Workspace — project lifecycle manager.
///
/// Thin coordinator over [AgentWorkspaceService] for the general agent:
/// ensure/select projects, resolve on-disk paths, import an external
/// directory (SAF copy target / desktop folder pick), and expose the file
/// watcher + checkpoint helpers in one place.
///
/// Full SAF (Storage Access Framework) UI integration is platform work that
/// lands with the file-picker wiring; this manager already accepts a source
/// directory so any picker can feed it.
library;

import 'dart:io';

import 'package:get/get.dart';

import '../agent_workspace.dart';
import 'checkpoint_manager.dart';
import 'file_watcher.dart';

/// Project lifecycle coordinator (registered in main deferred init).
class WorkspaceManager extends GetxService {
  final FileWatcher watcher = FileWatcher();

  Future<WorkspaceManager> init() async => this;

  AgentWorkspaceService? get _ws =>
      Get.isRegistered<AgentWorkspaceService>() ? Get.find<AgentWorkspaceService>() : null;

  /// All known projects (empty when the workspace service is down).
  List<AgentProject> get projects => _ws?.projects.toList() ?? const [];

  /// Create a project and return it (null when unavailable).
  Future<AgentProject?> ensureProject(String name, String framework) async {
    try {
      return await _ws?.createProject(name, framework);
    } catch (_) {
      return null;
    }
  }

  /// On-disk directory for a project ('' when unavailable).
  Future<String> projectPath(String projectId) async {
    try {
      final ws = _ws;
      if (ws == null) return '';
      return (await ws.dirFor(projectId)).path;
    } catch (_) {
      return '';
    }
  }

  /// Copy an external directory into a new agent project.
  ///
  /// Used by SAF / folder-picker flows: the picker grants access, Dart
  /// copies the tree into the sandboxed workspace. Copies every file as
  /// raw bytes (so images, fonts, archives and non-UTF-8 sources survive),
  /// skips VCS/dependency/build output, and never follows symlinks.
  /// Returns the project, or null when the source is unreadable.
  Future<AgentProject?> importExternalDirectory(
    String sourceDirPath,
    String name,
  ) async {
    final ws = _ws;
    if (ws == null) return null;
    final src = Directory(sourceDirPath);
    try {
      if (!await src.exists()) return null;
      final project = await ws.createProject(name, 'Imported');
      final srcRoot = src.absolute.path
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'/+$'), '');
      var copied = 0;
      var totalBytes = 0;

      await for (final entity
          in src.list(recursive: true, followLinks: false)) {
        if (copied >= AgentWorkspaceService.maxImportFiles) break;
        // Never follow or copy symlinks (canonical-path parity).
        try {
          if (FileSystemEntity.isLinkSync(entity.path)) continue;
        } catch (_) {
          continue;
        }
        if (entity is! File) continue;

        final full = entity.absolute.path.replaceAll('\\', '/');
        if (!full.startsWith('$srcRoot/')) continue;
        final rel = full.substring(srcRoot.length + 1);
        if (rel.isEmpty || _skipImportPath(rel)) continue;

        try {
          final size = await entity.length();
          if (size > AgentWorkspaceService.maxBinaryFileBytes) {
            continue;
          }
          if (totalBytes + size >
              AgentWorkspaceService.maxProjectBytes) {
            break;
          }
          final bytes = await entity.readAsBytes();
          final err = await ws.importFileBytes(project.id, rel, bytes);
          if (err == null) {
            copied++;
            totalBytes += bytes.length;
          }
        } catch (_) {
          // Unreadable file — skip it, keep the rest of the import.
        }
      }

      // No import checkpoint: the agent's pre-run checkpoint captures the
      // imported state, and duplicating a multi-GB tree wastes storage.
      await ws.touch(project.id);
      return project;
    } catch (_) {
      return null;
    }
  }

  /// Directories that never belong in an imported source workspace.
  /// Matched against every path segment, so monorepo-nested copies of
  /// `node_modules` / `build` / `target` are skipped too.
  static const _importSkipDirs = {
    '.git',
    '.dart_tool',
    '.gradle',
    '.idea',
    '.vs',
    '.checkpoints',
    'node_modules',
    'build',
    'dist',
    '.next',
    '.nuxt',
    'pods',
    '__pycache__',
    'target',
    'vendor',
  };

  static bool _skipImportPath(String rel) {
    for (final seg in rel.toLowerCase().split('/')) {
      if (_importSkipDirs.contains(seg)) return true;
    }
    return false;
  }

  CheckpointManager? get checkpoints =>
      Get.isRegistered<CheckpointManager>() ? Get.find<CheckpointManager>() : null;
}
