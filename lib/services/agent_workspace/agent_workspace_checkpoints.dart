part of '../agent_workspace.dart';

extension AgentWorkspaceCheckpoints on AgentWorkspaceService {

  // ── Checkpoints ──

  Future<Directory> _checkpointDir(String projectId) async {
    final projectDir = await dirFor(projectId);
    final cpDir = Directory('${projectDir.path}/.checkpoints');
    if (!await cpDir.exists()) await cpDir.create(recursive: true);
    return cpDir;
  }

  Map<String, List<Map>> _allCheckpointMeta() {
    try {
      final raw = Get.find<HiveService>().getSetting<Map>(AgentWorkspaceService._kCheckpoints);
      if (raw == null) return {};
      return raw.map((k, v) => MapEntry(k.toString(), List<Map>.from(v as List)));
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveCheckpointMeta(
      String projectId, List<Map> list) async {
    try {
      final all = _allCheckpointMeta();
      all[projectId] = list;
      await Get.find<HiveService>().setSetting(AgentWorkspaceService._kCheckpoints, all);
    } catch (_) {}
  }

  /// Save a snapshot of all project files. Returns the checkpoint ID.
  Future<String> saveCheckpoint(String projectId,
      {String? label, int insertions = 0, int deletions = 0}) async {
    final cpId = DateTime.now().millisecondsSinceEpoch.toString();
    final cpDir = await _checkpointDir(projectId);
    final targetDir = Directory('${cpDir.path}/$cpId');
    await targetDir.create(recursive: true);

    // Copy all project files into the checkpoint directory (including
    // dotfiles, so `.env`/CI configs can be undone too).
    final projectDir = await dirFor(projectId);
    var fileCount = 0;
    for (final path in await listFiles(projectId, includeHidden: true)) {
      try {
        final src = File('${projectDir.path}/$path');
        final dst = File('${targetDir.path}/$path');
        await dst.parent.create(recursive: true);
        await src.copy(dst.path);
        fileCount++;
      } catch (_) {}
    }

    // Save metadata.
    final meta = _allCheckpointMeta();
    final list = meta[projectId] ?? [];
    list.insert(
        0,
        ProjectCheckpoint(
          id: cpId,
          label: label ?? 'Auto-save',
          timestampMs: DateTime.now().millisecondsSinceEpoch,
          fileCount: fileCount,
          insertions: insertions,
          deletions: deletions,
        ).toMap());
    // Prune old checkpoints (keep AgentWorkspaceService.maxCheckpoints).
    while (list.length > AgentWorkspaceService.maxCheckpoints) {
      final oldest = list.removeLast();
      try {
        final oldDir = Directory('${cpDir.path}/${oldest['id']}');
        if (await oldDir.exists()) await oldDir.delete(recursive: true);
      } catch (_) {}
    }
    // Byte budget: walk newest → oldest and drop the tail once the kept
    // snapshots exceed it (the newest is always kept).
    var totalBytes = 0;
    var cut = list.length;
    for (var i = 0; i < list.length; i++) {
      totalBytes += await _dirBytes(Directory('${cpDir.path}/${list[i]['id']}'));
      if (i > 0 && totalBytes > AgentWorkspaceService.maxCheckpointBytes) {
        cut = i;
        break;
      }
    }
    if (cut < list.length) {
      for (var j = list.length - 1; j >= cut; j--) {
        try {
          final oldDir = Directory('${cpDir.path}/${list[j]['id']}');
          if (await oldDir.exists()) await oldDir.delete(recursive: true);
        } catch (_) {}
        list.removeAt(j);
      }
    }
    await _saveCheckpointMeta(projectId, list);
    return cpId;
  }

  /// Recursive byte size of a directory (symlinks skipped). Never throws.
  static Future<int> _dirBytes(Directory dir) async {
    var total = 0;
    try {
      if (!await dir.exists()) return 0;
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        try {
          if (e is File) total += await e.length();
        } catch (_) {}
      }
    } catch (_) {}
    return total;
  }

  /// List checkpoints for a project (newest first).
  Future<List<ProjectCheckpoint>> listCheckpoints(String projectId) async {
    final meta = _allCheckpointMeta();
    final list = meta[projectId] ?? [];
    return list.map(ProjectCheckpoint.fromMap).toList();
  }

  /// Rollback project files to a checkpoint. Returns the number of files restored.
  Future<int> rollbackToCheckpoint(String projectId, String checkpointId) async {
    final cpDir = await _checkpointDir(projectId);
    final srcDir = Directory('${cpDir.path}/$checkpointId');
    if (!await srcDir.exists()) return 0;

    // Clear current project files (except .checkpoints).
    final projectDir = await dirFor(projectId);
    await for (final e in projectDir.list(recursive: false)) {
      if (e is Directory && e.path.endsWith('.checkpoints')) continue;
      try {
        if (e is File) await e.delete();
        if (e is Directory) await e.delete(recursive: true);
      } catch (_) {}
    }

    // Copy checkpoint files back.
    var restored = 0;
    await for (final e in srcDir.list(recursive: true)) {
      if (e is File) {
        final rel = e.path.substring(srcDir.path.length + 1).replaceAll('\\', '/');
        final dst = File('${projectDir.path}/$rel');
        await dst.parent.create(recursive: true);
        await e.copy(dst.path);
        restored++;
      }
    }
    await touch(projectId);
    return restored;
  }

  /// Delete a specific checkpoint.
  Future<void> deleteCheckpoint(String projectId, String checkpointId) async {
    final cpDir = await _checkpointDir(projectId);
    final targetDir = Directory('${cpDir.path}/$checkpointId');
    if (await targetDir.exists()) await targetDir.delete(recursive: true);

    final meta = _allCheckpointMeta();
    final list = meta[projectId] ?? [];
    list.removeWhere((m) => m['id'] == checkpointId);
    await _saveCheckpointMeta(projectId, list);
  }

  // ── Per-file checkpoint access (binary-safe, for CheckpointManager) ──
  //
  // The full-project backup above is the baseline; these helpers read and
  // update single files inside it so the agent UI can undo/accept per file
  // without loading whole projects into memory.

  /// Directory of one checkpoint, or null when it does not exist.
  Future<Directory?> checkpointDirFor(
      String projectId, String checkpointId) async {
    try {
      final cpDir = await _checkpointDir(projectId);
      final clean = AgentWorkspaceService.sanitize(checkpointId);
      if (clean.isEmpty || clean.contains('/')) return null;
      final dir = Directory('${cpDir.path}/$clean');
      if (!await dir.exists()) return null;
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// Relative file paths inside one checkpoint (sorted).
  Future<List<String>> listCheckpointFiles(
      String projectId, String checkpointId) async {
    final dir = await checkpointDirFor(projectId, checkpointId);
    if (dir == null) return [];
    try {
      final out = <String>[];
      await for (final e
          in dir.list(recursive: true, followLinks: false)) {
        if (e is File) {
          out.add(e.path
              .substring(dir.path.length + 1)
              .replaceAll('\\', '/'));
        }
      }
      out.sort();
      return out;
    } catch (_) {
      return [];
    }
  }

  /// Read one checkpoint file as bytes (binary-safe). Null when absent.
  Future<Uint8List?> readCheckpointFile(
      String projectId, String checkpointId, String path) async {
    final dir = await checkpointDirFor(projectId, checkpointId);
    if (dir == null) return null;
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return null;
    try {
      final f = File('${dir.path}/$clean');
      if (!await f.exists()) return null;
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// Write/overwrite one file inside a checkpoint (accept semantics:
  /// the baseline follows accepted files). Returns error string or null.
  Future<String?> writeCheckpointFile(String projectId, String checkpointId,
      String path, Uint8List bytes) async {
    final dir = await checkpointDirFor(projectId, checkpointId);
    if (dir == null) return 'Checkpoint not found.';
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return 'Rejected path.';
    try {
      final out = File('${dir.path}/$clean');
      await out.parent.create(recursive: true);
      await out.writeAsBytes(bytes, flush: true);
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Delete one file inside a checkpoint (accept-of-deletion).
  Future<void> deleteCheckpointFile(
      String projectId, String checkpointId, String path) async {
    final dir = await checkpointDirFor(projectId, checkpointId);
    if (dir == null) return;
    final clean = AgentWorkspaceService.sanitize(path);
    if (clean.isEmpty) return;
    try {
      final f = File('${dir.path}/$clean');
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
