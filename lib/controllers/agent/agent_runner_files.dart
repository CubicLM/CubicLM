part of '../agent_runner_controller.dart';

extension AgentRunnerFiles on AgentRunnerController {
  /// Reload the project file list (jail-safe relative paths).
  Future<void> refreshFiles() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      files.clear();
      gitBranch.value = null;
      gitStatusSummary.value = null;
      return;
    }
    final list = await ws.listFiles(pid);
    files.assignAll(list);
    await refreshGitStatus();
  }

  /// Open a file in the viewer (preview-truncated read).
  /// Documents (PDF/Office) show their extracted text instead of
  /// raw bytes.
  Future<void> openProjectFile(String path) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    final ext = path.split('.').last.toLowerCase();
    const docExts = {'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp'};
    if (docExts.contains(ext)) {
      try {
        final dir = await ws.dirFor(pid);
        final abs = '${dir.path}/$path';
        String text;
        if (ext == 'pdf' || ext == 'pptx') {
          text = await DocumentExtractorService.extractText(abs, ext);
        } else {
          final bytes = await File(abs).readAsBytes();
          final doc = await OfficeIO.read(
              DocFile(name: path.split('/').last, bytes: bytes));
          text = doc.toPlainText();
        }
        if (text.trim().isEmpty) {
          text =
              '(No extractable text — this looks like a scanned-image document.)';
        }
        const cap = 200000;
        fileContents[path] = (
          text: text.length > cap ? text.substring(0, cap) : text,
          truncated: text.length > cap,
        );
        openFile.value = path;
        return;
      } catch (_) {
        // Fall through to the plain preview read.
      }
    }
    final rec = await ws.readFilePreview(pid, path);
    fileContents[path] = rec;
    openFile.value = path;
  }

  /// Insert an @mention for [path] at the end of the prompt.
  void insertMention(String path) {
    prompt.value =
        '${prompt.value.trimRight()} @${AgentRunnerController.sanitizeForMention(path)}'.trim();
  }


  // ── Checkpoints browser actions ─────────────────────────────────

  Future<void> refreshCheckpoints() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      checkpoints.clear();
      return;
    }
    checkpoints.assignAll(await ws.listCheckpoints(pid));
  }

  /// Restore the whole project to a saved checkpoint.
  Future<void> restoreCheckpoint(String id) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    final restored = await ws.rollbackToCheckpoint(pid, id);
    checkpointId.value = id; // per-file undo now diffs against it
    await refreshFiles();
    await refreshDiff();
    AppSnackbar.showTop('Restored',
        '$restored file(s) restored — checkpoint is now the undo baseline.');
  }

  Future<void> deleteCheckpoint(String id) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    await ws.deleteCheckpoint(pid, id);
    if (checkpointId.value == id) checkpointId.value = null;
    await refreshCheckpoints();
  }


}
