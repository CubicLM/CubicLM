part of '../agent_runner_controller.dart';

extension AgentRunnerTerminal on AgentRunnerController {
  /// Refresh git status & branch info for the active project.
  Future<void> refreshGitStatus() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      gitBranch.value = null;
      gitStatusSummary.value = null;
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      if (!await Directory('${dir.path}/.git').exists()) {
        gitBranch.value = null;
        gitStatusSummary.value = null;
        return;
      }
      final res = Get.isRegistered<SandboxManager>()
          ? await Get.find<SandboxManager>().run(
              'git status --short --branch',
              workDir: dir.path,
              timeout: const Duration(seconds: 10),
            )
          : await HostBackend().run(
              'git status --short --branch',
              workDir: dir.path,
              timeout: const Duration(seconds: 10),
            );
      if (res.exitCode == 0) {
        final lines = res.stdout.trim().split('\n');
        if (lines.isNotEmpty && lines.first.startsWith('## ')) {
          final branchLine = lines.first.substring(3).trim();
          gitBranch.value = branchLine.split('...').first;
          gitStatusSummary.value = '${lines.length - 1} changed';
          return;
        }
      }
    } catch (_) {}
    gitBranch.value = null;
    gitStatusSummary.value = null;
  }

  /// Add one line to the agent terminal pane.
  void termAppend(String text, {bool ok = true, bool muted = false}) {
    termLines.add(TerminalLine(text: text, ok: ok, muted: muted));
  }

  /// Run one shell command through the same RunCommandTool the agent
  /// uses — jailed to the project, classified by SandboxService, and
  /// gated by the approval dialog for risky commands.
  Future<void> runTermCommand(String command) async {
    final cmd = command.trim();
    if (cmd.isEmpty || termRunning.value || running.value) return;
    if (!Get.isRegistered<ToolRegistry>()) {
      termAppend('ToolRegistry is not running.', ok: false);
      return;
    }
    termRunning.value = true;
    termAppend('\$ $cmd', muted: true);
    try {
      final pid = projectId.value;
      final wsPath = (pid == null || pid.isEmpty)
          ? ''
          : ((await _ws?.dirFor(pid))?.path ?? '');
      final result = await Get.find<ToolRegistry>().callTool(
        'run_command',
        {'command': cmd, 'timeout_seconds': 120},
        ToolContext(
          workspacePath: wsPath,
          approve: (_, __) async => true, // registry still gates by risk
        ),
      );
      final out = result.output.trim();
      if (out.isNotEmpty) {
        final lines = out.split('\n');
        for (final l in lines.take(200)) {
          termAppend(l, ok: result.success);
        }
        final preview = lines.take(60).join('\n');
        _systemNote('```text\n$preview${lines.length > 60 ? '\n…(${lines.length - 60} more lines)' : ''}\n```');
      } else {
        _systemNote(result.success ? 'Command completed with no output.' : 'Command failed.');
      }
    } catch (e) {
      termAppend('$e', ok: false);
      _systemNote('Command failed: $e');
    } finally {
      termRunning.value = false;
    }
  }

  // ── File explorer actions ───────────────────────────────────────


  /// Clear terminal output lines.
  void clearTerminal() {
    termLines.clear();
    AppSnackbar.showTop('Terminal Cleared', 'Terminal output buffer cleared.');
  }


}
