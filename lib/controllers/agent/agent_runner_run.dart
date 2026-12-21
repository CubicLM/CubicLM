part of '../agent_runner_controller.dart';

extension AgentRunnerRun on AgentRunnerController {
  /// Start a run with the current prompt/project/attachments.
  Future<void> run() async {
    final runner = _runner;
    if (runner == null) {
      error.value = 'AgentRunner is not running yet. Restart the app.';
      return;
    }
    var text = prompt.value.trim();
    if (text.isEmpty || running.value) return;

    _cancelled = false;
    running.value = true;
    activity.value = 'Thinking…';
    // Continuing a chat keeps its transcript (newChat() already cleared a
    // fresh one); echo this turn so the conversation reads top-to-bottom.
    final displayPrompt = text;
    final activeIdx = chats.indexWhere((c) => c.id == activeChatId.value);
    final priorHistory = activeIdx < 0
        ? <Map<String, dynamic>>[]
        : List<Map<String, dynamic>>.from(chats[activeIdx].history);
    events.add(AgentEvent.user(displayPrompt));
    answer.value = '';
    changedFiles.clear();
    checkpointId.value = null;
    error.value = null;
    _diff = const FileDiff();
    _startElapsed();

    // Attachments ride with the prompt (chat-composer parity): file
    // contents join the text, images go to the cloud provider only.
    String? imageBase64;
    try {
      imageBase64 = selectedImageBase64.value ??
          (selectedImagePath.value != null
              ? base64Encode(await File(selectedImagePath.value!)
                  .readAsBytes())
              : null);
      if (imageBase64 != null && imageBase64.length > 5 * 1024 * 1024) {
        imageBase64 = null; // too large for a request body
      }
    } catch (_) {
      imageBase64 = null;
    }
    final fileName = selectedFileName.value;
    final fileContent = selectedFileContent.value;
    if (fileName != null &&
        fileContent != null &&
        fileContent.trim().isNotEmpty &&
        fileContent != 'Extracting text…') {
      final clipped = fileContent.length > 40000
          ? '${fileContent.substring(0, 40000)}…'
          : fileContent;
      text = '$text\n\n[Attached file: $fileName]\n$clipped';
    }
    clearAttachments();

    final pid = projectId.value;
    _agentLog('agent run started '
        '(${useLocal.value ? 'local' : 'cloud'}'
        '${pid == null || pid.isEmpty ? ', Q&A' : ', project'})');

    // Clear the previous plan so a stale checklist never shows.
    try {
      if (Get.isRegistered<ToolRegistry>()) {
        final tool = Get.find<ToolRegistry>().getTool('todo_write');
        if (tool is TodoWriteTool) tool.current.clear();
      }
    } catch (_) {}

    await _progress?.showStarted(useLocal.value ? 'Local agent' : 'Agent');
    final runTools = <String>[];

    try {
      final stream = runner.run(
        text,
        config: AgentConfig(
          maxIterations: maxIterations.value,
          useLocal: useLocal.value,
          projectId: pid,
          planMode: planMode.value,
          imageBase64: imageBase64,
        ),
        history: priorHistory,
      );
      await for (final event in stream) {
        if (_cancelled) break;
        events.add(event);
        switch (event.kind) {
          case AgentEventKind.text:
            answer.value +=
                (answer.value.isEmpty ? '' : '\n\n') + event.text;
            activity.value = 'Writing response…';
            break;
          case AgentEventKind.user:
            break;
          case AgentEventKind.reasoning:
            break;
          case AgentEventKind.toolCompleted:
            runTools.add(event.toolName);
            for (final f in event.modifiedFiles) {
              if (!changedFiles.contains(f)) changedFiles.add(f);
            }
            activity.value = event.argsPreview.isEmpty
                ? event.toolName
                : '${event.toolName} ${event.argsPreview}';
            await _progress?.showProgress(event.toolName);
            break;
          case AgentEventKind.checkpoint:
            checkpointId.value = event.checkpointId;
            break;
          case AgentEventKind.error:
            error.value = event.text;
            break;
          case AgentEventKind.cancelled:
            break;
          case AgentEventKind.toolStarted:
            activity.value = '${event.toolName}…';
            break;
          case AgentEventKind.complete:
            break;
        }
      }
    } catch (e) {
      error.value = e.toString();
    } finally {
      running.value = false;
      activity.value = '';
      _stopElapsed();
      if (error.value != null) {
        _agentLog('agent run failed',
            warn: true, details: error.value);
        // Environment/workspace failures the model cannot fix get their own
        // ERROR row so the workspace's weaknesses stay visible in System Logs.
        AgentDiagnostics.runFailed(error.value!);
      } else if (_cancelled) {
        AppLogService.trailAction('agent run cancelled');
      } else {
        AppLogService.trailAction('agent run finished');
      }
      var finalAnswer = answer.value.trim();
      if (finalAnswer.isEmpty && (runTools.isNotEmpty || changedFiles.isNotEmpty)) {
        final uniqueTools = runTools.toSet().join(', ');
        final touched = changedFiles.isEmpty ? '' : ' Modified: ${changedFiles.join(', ')}.';
        finalAnswer = '[Executed tools: $uniqueTools.$touched]';
      }
      final updatedHistory = <Map<String, dynamic>>[
        ...priorHistory,
        {'role': 'user', 'content': displayPrompt},
        if (finalAnswer.isNotEmpty)
          {'role': 'assistant', 'content': finalAnswer},
      ];
      await _persistCurrentChat(history: updatedHistory);
      await refreshDiff();
      await refreshFiles();
      await refreshCheckpoints();
      if (_cancelled) {
        await _progress?.cancel();
      } else if (error.value != null) {
        await _progress?.showFinished('Agent failed');
      } else {
        await _progress?.showFinished('Agent finished');
      }
    }
  }

  /// Continue an interrupted or iteration-limited run without wiping the
  /// user's composer draft.
  Future<void> continueRun() async {
    await runWithPrompt(
        'Continue from where you stopped and finish the remaining steps.');
  }

  /// Run the agent with an explicit prompt (e.g. Preview error auto-fix).
  Future<void> runWithPrompt(String overridePrompt) async {
    if (running.value || overridePrompt.trim().isEmpty) return;
    final previous = prompt.value;
    prompt.value = overridePrompt.trim();
    try {
      await run();
    } finally {
      if (prompt.value == overridePrompt.trim()) {
        prompt.value = previous;
      }
    }
  }

  /// Create a new project from a starter template and select it.
  Future<AgentProject?> createTemplateProject(
      String name, String templateType) async {
    final ws = _ws;
    if (ws == null || running.value) return null;
    final proj = await ws.createProjectFromTemplate(name, templateType);
    await selectProject(proj.id);
    _notify('Project created', '${proj.name} ($templateType)');
    return proj;
  }

  /// Rename the active project.
  Future<void> renameCurrentProject(String newName) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || newName.trim().isEmpty) {
      return;
    }
    await ws.renameProject(pid, newName.trim());
    ws.projects.refresh();
  }

  /// Fork the active project and switch to the fork.
  Future<void> forkCurrentProject() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    final forked = await ws.forkProject(pid);
    if (forked != null) {
      await selectProject(forked.id);
      _notify('Project forked', forked.name);
    }
  }

  /// Delete the active project and clear selection.
  Future<void> deleteCurrentProject() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    await ws.deleteProject(pid);
    await selectProject(null);
    _notify('Deleted', 'Project removed.');
  }

  /// Request cancellation (checked between loop steps).
  void cancel() {
    _cancelled = true;
    _runner?.cancel();
  }


  /// Retry the last agent run prompt if available.
  Future<void> retryLastRun() async {
    final lastPrompt = prompt.value.trim().isNotEmpty ? prompt.value : (chats.isNotEmpty ? chats.first.prompt : '');
    if (lastPrompt.isEmpty) {
      AppSnackbar.showTop('Nothing to Retry', 'No recent prompt found to retry.');
      return;
    }
    AppSnackbar.showTop('Retrying Run', 'Re-submitting last prompt with diagnostics...');
    prompt.value = lastPrompt;
    await run();
  }

}
