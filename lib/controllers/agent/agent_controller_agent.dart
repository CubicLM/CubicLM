/// AgentMode bridge: runs the real tool-calling loop (AgentRunner)
/// against a CubicWeb project and mirrors every event into the Chat
/// activity timeline as its own framed step (thinking / tool /
/// terminal / file / done) — one card per tool call, expandable,
/// with output detail and tap-to-open for files it changed.
part of '../agent_controller.dart';

extension AgentControllerAgent on AgentController {
  /// Run [prompt] through [AgentRunner] jailed to project [p].
  /// Returns true when the run completed; the caller decides the
  /// classic-path fallback. Steps land live (per-event snapshots),
  /// and changed files are applied by the tools themselves (the
  /// runner checkpoints before the run, so cancel = rollback).
  Future<bool> runAgentBuild({
    required AgentProject p,
    required String prompt,
    required String system,
  }) async {
    try {
      if (!Get.isRegistered<AgentRunner>()) return false;
      final runner = Get.find<AgentRunner>();
      // Pause holds at the tool/LLM seams inside the runner too.
      runner.pauseGate = () => _waitIfPaused();
      final settings = Get.find<SettingsController>();
      final useLocal = settings.inferenceMode.value != 'cloud';
      final history = <Map<String, dynamic>>[
        for (final m in transcript)
          if (m['role'] == 'user' || m['role'] == 'assistant')
            {
              'role': m['role'],
              'content': (m['text'] ?? '').toString(),
            },
      ];
      final config = AgentConfig(
        useLocal: useLocal,
        projectId: p.id,
        systemPrompt: system,
        imageBase64: attachedImage.value,
        maxIterations: 24,
        maxContextChars: AgentController.maxContextChars,
      );
      step('phase', 'Agent mode — ${p.framework} project');
      var sawTool = false;
      await for (final e in runner.run(prompt,
          config: config, history: history)) {
        if (_cancelled) {
          runner.cancel();
          break;
        }
        await _waitIfPaused();
        if (_cancelled) break;
        switch (e.kind) {
          case AgentEventKind.reasoning:
            if (e.text.trim().isNotEmpty) step('thinking', e.text.trim());
            break;
          case AgentEventKind.toolStarted:
            sawTool = true;
            stepWorking(e.argsPreview.isEmpty
                ? e.toolName
                : '${e.toolName} · ${e.argsPreview}');
            break;
          case AgentEventKind.toolCompleted:
            await _recordToolStep(e);
            break;
          case AgentEventKind.text:
            if (e.text.trim().isNotEmpty) {
              step('thinking', e.text.trim());
            }
            break;
          case AgentEventKind.checkpoint:
            step('phase', 'Checkpoint saved — rollback available');
            break;
          case AgentEventKind.error:
            step('error', e.text);
            _log('Agent run error', e.text);
            break;
          case AgentEventKind.cancelled:
            break;
          case AgentEventKind.complete:
          case AgentEventKind.user:
            break;
        }
      }
      await refreshFiles();
      _touch();
      return sawTool && !_cancelled;
    } catch (e) {
      _log('Agent build failed', e);
      return false;
    }
  }

  /// One framed timeline step per completed tool call: tool name +
  /// args preview as the headline, bounded output as detail, and a
  /// tap-to-open file step for each file the tool changed.
  Future<void> _recordToolStep(AgentEvent e) async {
    final label = e.argsPreview.isEmpty
        ? e.toolName
        : '${e.toolName} · ${e.argsPreview}';
    final detail = e.output.trim();
    step(e.success ? 'terminal' : 'error', label,
        detail: detail.isEmpty ? null : detail);
    for (final path in e.modifiedFiles) {
      final diff = await _diffForToolFile(path);
      step('file', '${e.toolName} → $path', path: path, diff: diff);
    }
  }

  /// Bounded diff for a tool-changed file: new content is read from
  /// disk (tools already wrote it) and diffed against the run's
  /// before-snapshot. Falls back to no diff when unavailable.
  Future<String?> _diffForToolFile(String path) async {
    try {
      final p = project.value;
      if (p == null) return null;
      final before = agentBeforeFiles[path];
      final after = await _ws.readFile(p.id, path);
      if (after == null) return null;
      return fileDiffBody(before ?? '', after);
    } catch (_) {
      return null;
    }
  }

  /// Capture pre-run file contents for tool diffs (path → content).
  /// Cleared when the run ends. Bounded: files over 200KB skipped.
  Future<void> _captureAgentBefore(AgentProject p) async {
    try {
      agentBeforeFiles.clear();
      final all = await _ws.listFiles(p.id);
      for (final path in all) {
        final c = await _ws.readFile(p.id, path);
        if (c != null && c.length <= 200000) agentBeforeFiles[path] = c;
      }
    } catch (_) {}
  }
}
