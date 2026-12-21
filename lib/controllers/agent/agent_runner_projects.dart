part of '../agent_runner_controller.dart';

extension AgentRunnerProjects on AgentRunnerController {
  /// Import an external folder (SAF picker on Android) as a new project.
  Future<void> importFolder() async {
    if (importing.value || running.value) return;
    if (!Get.isRegistered<WorkspaceManager>()) {
      AppSnackbar.showTop(
          'Unavailable', 'Workspace manager is not running.');
      return;
    }
    importing.value = true;
    String? stagedDir;
    try {
      String? dir;
      var name = 'Imported';
      if (!kIsWeb && Platform.isAndroid) {
        // Scoped storage blocks direct reads of shared folders: pick a SAF
        // tree, copy it into app-private cache, then import from there.
        final picked = await ExportFile.pickExportFolder(readOnly: true);
        if (picked == null) return; // user cancelled
        name = picked['name']?.trim() ?? '';
        final copied = await ExportFile.copyTreeToCache(picked['uri'] ?? '');
        stagedDir = copied?['path']?.toString();
        if (stagedDir == null || stagedDir.isEmpty) {
          AppSnackbar.showTop(
              'Import failed',
              'Could not read that folder. Pick it again and allow access; '
                  'cloud-only providers may not expose files.');
          _agentLog('project import failed', warn: true,
              details: picked['uri']);
          return;
        }
        dir = stagedDir;
      } else {
        try {
          dir = await FilePicker.getDirectoryPath(
            dialogTitle: 'Pick a project folder to import',
          );
        } catch (e) {
          AppSnackbar.showTop('Picker failed', '$e');
          return;
        }
        if (dir == null || dir.isEmpty) return; // user cancelled
        name = dir.split(Platform.pathSeparator).last;
      }
      final project = await Get.find<WorkspaceManager>()
          .importExternalDirectory(dir, name.isEmpty ? 'Imported' : name);
      if (project == null) {
        AppSnackbar.showTop(
            'Import failed',
            'Could not read that folder. On Android, pick a folder in '
                'internal storage (not a cloud/SAF provider) and grant '
                'storage access, then retry.');
        _agentLog('project import failed', warn: true, details: dir);
        return;
      }
      projectId.value = project.id;
      await loadChatsFor(project.id);
      await refreshFiles();
      await refreshCheckpoints();
      AppSnackbar.showTop(
          'Imported', '${project.name} is ready (${files.length} files).');
      AppLogService.trailAction('project imported (${project.id})');
    } finally {
      importing.value = false;
      if (stagedDir != null) {
        try {
          await Directory(stagedDir).delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  // ── Enhanced Workspace & Agent Features (1, 2, 3, 4) ─────────────

  /// Create a new file in the active project workspace.
  Future<void> createNewProjectFile(String path, String content) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('Error', 'No active project selected.');
      return;
    }
    try {
      await ws.writeFile(pid, path, content);
      await ws.touch(pid);
      await refreshFiles();
      AppSnackbar.showTop('File Created', 'Successfully created $path');
      AppLogService.trailAction('agent file created: $path');
    } catch (e) {
      AppSnackbar.showTop('Creation Failed', '$e');
    }
  }

  /// Delete a file from the active project workspace.
  Future<void> deleteProjectFile(String path) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    try {
      await ws.deleteFile(pid, path);
      await ws.touch(pid);
      await refreshFiles();
      if (openFile.value == path) {
        openFile.value = null;
      }
      fileContents.remove(path);
      AppSnackbar.showTop('File Deleted', 'Successfully deleted $path');
      AppLogService.trailAction('agent file deleted: $path');
    } catch (e) {
      AppSnackbar.showTop('Deletion Failed', '$e');
    }
  }

}
