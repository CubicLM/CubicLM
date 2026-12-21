/// CubicWeb Builder feature file: agent_controller_terminal
part of '../agent_controller.dart';
/// Shell/CLI execution inside the builder terminal.
extension AgentControllerTerminal on AgentController {
  /// Alias for runShellCommand to support interactive studio naming.
  Future<void> runTerminal(String command) => runShellCommand(command);

  /// Run a real shell command in the project dir (or app docs when no
  /// project). Output streams into the terminal buffer with exit code.
  /// `node --version`, `npm install`, `ls` etc. produce ACTUAL output.
  Future<void> runShellCommand(String command) async {
    final cmd = command.trim();
    if (cmd.isEmpty) return;
    if (!ProcessRunner.isSupported) {
      term('✗ shell unavailable on Web builds.');
      return;
    }
    // Secrets never hit the log or the persisted history.
    term('> ${redactCommand(cmd)}');
    try {
      Get.find<CliManagerService>().recordCommand(cmd);
    } catch (_) {}
    final parts = _splitCommand(cmd);
    if (parts.isEmpty) return;
    String workDir;
    try {
      final p = project.value;
      if (p == null) {
        // No project: run in the app's private docs dir (never a fake
        // project dir, never outside the sandbox).
        workDir = (await getApplicationDocumentsDirectory()).path;
      } else {
        workDir = (await _ws.dirFor(p.id)).path;
      }
    } catch (_) {
      workDir = '';
    }
    Map<String, String>? env;
    try {
      env = await Get.find<CliManagerService>().managedEnv();
    } catch (_) {}
    // Evidence buffer for classification (stderr-ish tail, capped).
    final evidence = StringBuffer();
    void collect(String line) {
      if (evidence.length < 2000) {
        evidence.writeln(line);
        if (evidence.length > 2000) {
          final s = evidence.toString();
          evidence
            ..clear()
            ..write(s.substring(s.length - 2000));
        }
      }
    }

    try {
      final exe =
          await ProcessRunner.resolveExecutable(parts.first) ?? parts.first;
      final session = await ProcessRunner.startSession(
        exe,
        parts.sublist(1),
        workingDirectory: workDir.isEmpty ? null : workDir,
        environment: env,
        commandLabel: cmd,
      );
      final sub1 = session.stdoutLines.listen((l) {
        term(l);
        collect(l);
      });
      final sub2 = session.stderrLines.listen((l) {
        term(l);
        collect(l);
      });
      final code = await session.exitCode;
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
      term(code == 0 ? '✓ exit 0' : '✗ exit $code');
      // Classify failures at the source (§12/39): environment evidence
      // becomes a System Log; ordinary failures stay terminal-only.
      if (code != 0) {
        try {
          final ev = _cw?.logClassified(
            component: 'TERMINAL',
            operation: 'shell',
            command: cmd,
            exitCode: code,
            stderr: evidence.toString(),
            platform: _cwPlatform(),
            projectId: project.value?.id ?? '',
            traceId: currentTraceId,
          );
          if (ev != null) {
            term(
                '■ ${ev.errorCode} — ${ev.title} (see System Logs; no code rewrite)');
          }
        } catch (_) {}
      }
      // Adopt terminal-installed CLIs into the manager (§34).
      if (code == 0) {
        try {
          final found =
              await Get.find<CliManagerService>().detectAfterCommand(cmd, code);
          if (found != null) {
            detectedCliId.value = found.id;
            detectedCliVersion.value =
                Get.find<CliManagerService>().versions[found.id] ?? '';
          }
        } catch (_) {}
      }
    } catch (e) {
      term('✗ could not run "${redactCommand(cmd)}": $e');
      // Spawn failure IS evidence (executable missing, exec format…).
      try {
        final ev = _cw?.logClassified(
          component: 'TERMINAL',
          operation: 'shell-spawn',
          command: cmd,
          exception: e,
          processSpawnFailed: true,
          platform: _cwPlatform(),
          projectId: project.value?.id ?? '',
          traceId: currentTraceId,
        );
        if (ev != null) {
          term('■ ${ev.errorCode} — ${ev.title} (see System Logs)');
        }
      } catch (_) {}
    }
  }

  // ── Interactive CLI sessions ──

  /// Launch a managed CLI's real executable inside the current project
  /// (shared workspace) and attach the terminal input to its stdin.
  Future<void> openCli(String manifestId) async {
    CliManagerService mgr;
    try {
      mgr = Get.find<CliManagerService>();
    } catch (_) {
      term('✗ CLI manager unavailable.');
      return;
    }
    final m = mgr.manifestById(manifestId);
    if (m == null) return;
    await stopActiveCli(silent: true);
    String workDir;
    try {
      final p = project.value;
      workDir = p == null
          ? (await getApplicationDocumentsDirectory()).path
          : (await _ws.dirFor(p.id)).path;
    } catch (_) {
      term('✗ could not resolve working directory.');
      return;
    }
    try {
      final session = await mgr.launchInProject(m, workDir);
      activeCliId.value = m.id;
      final where = project.value?.name ?? 'sandbox';
      term(
          '▶ ${m.displayName} started (pid ${session.pid}) in $where — type below to interact, ■ to stop');
      session.stdoutLines.listen(term);
      session.stderrLines.listen(term);
      unawaited(session.exitCode.then((code) {
        if (activeCliId.value == m.id) activeCliId.value = null;
        term(code == 0
            ? '■ ${m.displayName} exited (0)'
            : '■ ${m.displayName} exited ($code)');
      }));
    } catch (e) {
      term('✗ could not start ${m.displayName}: $e');
      AppSnackbar.showTop(
        '${m.displayName} could not start',
        '$e',
        logHistory: false,
      );
    }
  }

  /// Send a line to the attached CLI's stdin (redacted in logs).
  void sendStdinToCli(String line) {
    final id = activeCliId.value;
    if (id == null) return;
    try {
      final s = Get.find<CliManagerService>().launchedSession(id);
      if (s == null) {
        activeCliId.value = null;
        term('■ session already ended');
        return;
      }
      term('› ${redactCommand(line)}');
      s.writeStdin('$line\n');
    } catch (_) {
      activeCliId.value = null;
    }
  }

  /// Stop the attached CLI: Ctrl+C (SIGINT) first, SIGTERM fallback.
  Future<void> stopActiveCli({bool silent = false}) async {
    final id = activeCliId.value;
    if (id == null) return;
    activeCliId.value = null;
    CliManagerService? mgr;
    try {
      mgr = Get.find<CliManagerService>();
    } catch (_) {}
    final s = mgr?.launchedSession(id);
    if (s == null) {
      if (!silent) term('■ session already ended');
      return;
    }
    if (!silent) term('■ stopping (Ctrl+C)…');
    try {
      await s.interrupt();
      await s.exitCode.timeout(const Duration(seconds: 3));
      if (!silent) term('■ stopped');
    } catch (_) {
      try {
        await mgr?.killLaunched(id);
        if (!silent) term('■ stopped');
      } catch (_) {}
    }
  }

  /// "Ask AI to Fix": send the latest terminal failure to the builder
  /// agent with command + error + project context (info only, the agent
  /// edits files through its normal confirmed flow).
  Future<void> askAiToFixTerminalError() async {
    if (generating.value || fixing.value || stopping.value) return;
    final p = project.value;
    if (p == null) {
      AppSnackbar.showTop('No project open',
          'Open or build a project first, then ask AI to fix.',
          logHistory: false);
      return;
    }
    final lines = terminal.toList();
    String lastCmd = '';
    final errs = <String>[];
    for (var i = lines.length - 1;
        i >= 0 && errs.length < 15 && (lines.length - i) < 60;
        i--) {
      final l = lines[i];
      final stripped = l.replaceFirst(RegExp(r'^\[\d{2}:\d{2}:\d{2}\] '), '');
      if (stripped.startsWith('> ') && lastCmd.isEmpty) {
        lastCmd = stripped.substring(2);
      }
      if (RegExp(r'✗|error|Error|ERR|failed|FAIL|Exception|EACCES|ENOENT')
          .hasMatch(l)) {
        errs.insert(0, l);
      }
    }
    if (errs.isEmpty) {
      AppSnackbar.showTop('No errors', 'The terminal shows no recent failures.',
          logHistory: false);
      return;
    }
    topic.value = 'Fix this terminal failure in the "${p.name}" project'
        '${lastCmd.isEmpty ? '' : ' (command: $lastCmd)'}:\n'
        '${errs.join('\n')}\n\n'
        'LOCAL DEV CLIs (on-device): ${_cliContextLine()}\n'
        'Return a files-JSON object with the corrected files (complete new contents).';
    await modifyProject();
  }

  /// Cloud fallback tap (§18/41): no backend is bundled, so this
  /// records CW-CLOUD-001 (the ORIGINAL local failure stays visible)
  /// and explains honestly instead of pretending to deploy.
  void useCloudFallback() {
    final p = project.value;
    try {
      _cw?.log(
        severity: CwSeverity.warning,
        category: CwCategory.cloud,
        component: 'CLOUD',
        errorCode: CwCodes.cloudUnavailable,
        title: CwCodes.titleFor(CwCodes.cloudUnavailable),
        message:
            'Cloud execution was requested${p == null ? '' : ' for "${p.name}"'}, but no cloud runtime is configured in this build.',
        operation: 'cloud-fallback',
        projectId: p?.id ?? '',
        traceId: currentTraceId,
        platform: _cwPlatform(),
        aiCanFix: false,
      );
    } catch (_) {}
    AppSnackbar.showTop(
      'Cloud runtime',
      cloudRuntime.unavailableReason,
      logHistory: false,
    );
  }

  /// First-run welcome lines (§61). Shown once ever.
  Future<void> ensureTerminalWelcome() async {
    try {
      final mgr = Get.find<CliManagerService>();
      if (await mgr.consumeWelcome()) {
        term('Welcome to CubicLM Terminal');
        term('• Run real commands: node --version · npm install · ls');
        term('• Tap the package icon to install AI coding CLIs');
        term('• Launched CLIs run inside the current project');
      }
    } catch (_) {}
  }

  /// One info line for AI prompts so the agent knows local CLIs (§33).
  String _cliContextLine() {
    try {
      return Get.find<CliManagerService>().cliContextLine();
    } catch (_) {
      return 'none installed';
    }
  }

  /// Minimal shell-like split (handles single/double quotes).
  List<String> _splitCommand(String cmd) {
    final out = <String>[];
    final buf = StringBuffer();
    String? quote;
    for (var i = 0; i < cmd.length; i++) {
      final ch = cmd[i];
      if (quote != null) {
        if (ch == quote) {
          quote = null;
        } else {
          buf.write(ch);
        }
      } else if (ch == '"' || ch == "'") {
        quote = ch;
      } else if (ch == ' ' || ch == '\t') {
        if (buf.isNotEmpty) {
          out.add(buf.toString());
          buf.clear();
        }
      } else {
        buf.write(ch);
      }
    }
    if (buf.isNotEmpty) out.add(buf.toString());
    return out;
  }
}
