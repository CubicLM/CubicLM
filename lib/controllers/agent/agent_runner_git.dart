part of '../agent_runner_controller.dart';

extension AgentRunnerGit on AgentRunnerController {
  /// One-click commit with a generated conventional-commit message.
  Future<void> commitChanges() async {
    final message = autoCommitMessage();
    _systemNote('Committing: `$message`');
    await runTermCommand('git add -A && git commit -m "$message"');
  }

  /// Derive a readable commit message from the files the last run touched.
  String autoCommitMessage() {
    final files = changedFiles.toList();
    if (files.isEmpty) return 'chore: update workspace';
    final lower = files.map((f) => f.toLowerCase()).toList();
    bool any(bool Function(String) test) => lower.any(test);
    bool all(bool Function(String) test) => lower.every(test);

    var prefix = 'feat';
    if (all((f) => f.endsWith('.md'))) {
      prefix = 'docs';
    } else if (any((f) => f.contains('test'))) {
      prefix = 'test';
    } else if (all((f) =>
        f.endsWith('.json') ||
        f.endsWith('.yaml') ||
        f.endsWith('.yml') ||
        f.endsWith('.toml'))) {
      prefix = 'chore';
    } else if (any((f) => f.endsWith('.css'))) {
      prefix = 'style';
    } else if (any((f) => f.contains('fix'))) {
      prefix = 'fix';
    }
    final names = files.take(3).map((f) => f.split('/').last).join(', ');
    final suffix = files.length > 3 ? ' +${files.length - 3} more' : '';
    return '$prefix: update $names$suffix'
        .replaceAll('\n', ' ')
        .replaceAll('"', "'");
  }


  /// Re-diff the project against the run's checkpoint baseline.
  Future<void> refreshDiff() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    try {
      _diff = await cp.diffAgainstCheckpoint(pid, cpId);
      changedFiles.assignAll(_diff.allChanged);
    } catch (_) {}
  }

  /// Undo one file to its baseline content.
  Future<void> undoFile(String path) async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    final err = await cp.undoFile(pid, cpId, path);
    if (err == null) {
      await refreshDiff();
    } else {
      error.value = err;
    }
  }

  /// Undo every changed file.
  Future<void> undoAll() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    await cp.undoAll(pid, cpId, _diff);
    await refreshDiff();
  }

  /// Accept one file: the baseline follows it, so later undo-all skips it.
  Future<void> acceptFile(String path) async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    final err = await cp.acceptFile(pid, cpId, path);
    if (err == null) {
      await refreshDiff();
    } else {
      error.value = err;
    }
  }

  /// Accept the current state (baseline follows every changed file).
  Future<void> acceptAll() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) {
      _diff = const FileDiff();
      changedFiles.clear();
      return;
    }
    await cp.acceptAll(pid, cpId, _diff);
    await refreshDiff();
  }

  /// Roll back the whole project to the pre-run checkpoint.
  Future<void> rollbackCheckpoint() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || cpId == null || ws == null) return;
    try {
      await ws.rollbackToCheckpoint(pid, cpId);
      await refreshDiff();
    } catch (_) {}
  }

  /// Export the selected project as a ZIP (auto-saved + Share sheet).
  ///
  /// Excludes VCS/dependency/build/checkpoint dirs ([exportZipExcludedPrefixes])
  /// and skips files over 10 MB so one huge asset can't OOM the encoder.
  Future<void> exportProjectZip() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('No project', 'Select a project first.');
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      final archive = Archive();
      var skipped = 0;
      for (final path in await ws.listFiles(pid)) {
        if (exportZipExcludedPrefixes.any((p) => path.startsWith(p))) {
          continue;
        }
        try {
          final bytes = await File('${dir.path}/$path').readAsBytes();
          if (bytes.length > 10 * 1024 * 1024) {
            skipped++;
            continue;
          }
          archive.addFile(ArchiveFile(path, bytes.length, bytes));
        } catch (_) {
          skipped++;
        }
      }
      if (archive.isEmpty) {
        AppSnackbar.showTop('Nothing to export', 'The project is empty.');
        return;
      }
      final out = ZipEncoder().encode(archive);
      if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final safeName = pid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(out),
        fileName: 'cubiclm_project_${safeName}_$stamp.zip',
        mimeType: 'application/zip',
        category: 'agent',
      );
      if (skipped > 0) {
        AppSnackbar.showTop(
            'Export done', '$skipped file(s) skipped (too large).');
      }
      AppLogService.trailAction(
          'project exported (ZIP${skipped > 0 ? ', $skipped skipped' : ''})');
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e');
      _agentLog('project export failed', warn: true, details: '$e');
    }
  }

  /// Deploy project files to Vercel or Netlify via DeployService.
  Future<void> deployProject(String provider, String token) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('Deploy failed', 'No project selected.');
      return;
    }
    try {
      AppSnackbar.showTop('Deploying...', 'Preparing project files for $provider');
      final dir = await ws.dirFor(pid);
      final binaryMap = <String, Uint8List>{};
      final list = await ws.listFiles(pid);
      for (final path in list) {
        if (path.endsWith('/')) continue;
        if (exportZipExcludedPrefixes.any((p) => path.startsWith(p))) continue;
        try {
          final bytes = await File('${dir.path}/$path').readAsBytes();
          if (bytes.length > 5 * 1024 * 1024) continue;
          binaryMap[path] = bytes;
        } catch (_) {}
      }
      final deployService = Get.isRegistered<DeployService>()
          ? Get.find<DeployService>()
          : Get.put(DeployService());
      final project = ws.projects.firstWhereOrNull((p) => p.id == pid);
      final projName = project?.name ?? 'cubiclm-app';
      final result = await deployService.deploy(
        provider: provider,
        token: token,
        projectName: projName,
        files: const {},
        binaryFiles: binaryMap,
      );
      AppSnackbar.showTop('Deployed successfully!', result.url);
      _systemNote('**Deployment successful!**\n\n- Provider: ${result.provider}\n- URL: [${result.url}](${result.url})');
    } catch (e) {
      AppSnackbar.showTop('Deploy failed', '$e');
    }
  }


}
