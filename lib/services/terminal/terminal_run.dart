part of 'terminal_service.dart';

extension TerminalRun on TerminalService {
  /// Run [command], streaming output into [lines]. Blocked commands are
  /// rejected without spawning a process. Returns the exit code.
  ///
  /// On POSIX shells with a known working directory the command runs
  /// wrapped in CWD tracking (Mobile-Harness marker protocol), so `cd`,
  /// `pushd`, subshells and scripts all update the prompt correctly —
  /// no fragile client-side `cd` parsing. Windows keeps the legacy path.
  Future<int> runCommand(String command, {Duration? timeout}) async {
    final raw = command.trim();
    if (raw.isEmpty) return -1;
    if (isRunning.value) return -1;

    final blocked = SandboxService.isCommandBlocked(raw);
    if (blocked != null) {
      _append(TerminalLine('Blocked: $blocked', isError: true));
      lastExitCode.value = -1;
      AppLogService.trailAction('terminal blocked ($blocked)');
      return -1;
    }

    // Package installs never stall on interactive prompts.
    final cmd = withAutoConfirm(raw);
    // Fresh detection scope per command; pre-seed from well-known
    // dev-server invocations (reference-app parity).
    previewUrl.value = findServerUrlFromCommand(cmd);

    // Marker-tracked runs (POSIX + known cwd). Everything else keeps the
    // legacy `cd` parser below.
    final tracked = !Platform.isWindows && workingDir.value.isNotEmpty;
    final marker =
        '${cwdMarkerPrefix}_${DateTime.now().microsecondsSinceEpoch}_${lines.length}_';
    final shellCmd =
        tracked ? wrapWithCwdTracking(cmd, workingDir.value, marker) : cmd;

    // CWD tracking for cd commands (legacy path: Windows, or no cwd yet).
    if (!tracked && _isCdCommand(cmd)) {
      final newDir = _resolveCdTarget(cmd);
      if (newDir != null) {
        final ok = await setWorkingDir(newDir);
        if (!ok) {
          _append(
              TerminalLine('cd: no such directory: $newDir', isError: true));
          lastExitCode.value = 1;
        } else {
          _append(TerminalLine('\$ $cmd', isCommand: true));
          lastExitCode.value = 0;
        }
        return lastExitCode.value!;
      }
    }

    _append(TerminalLine('\$ $cmd', isCommand: true));
    _pushHistory(cmd);
    isRunning.value = true;
    _stopRequested = false;
    try {
      int exitCode;
      var shownChars = 0;
      if (Get.isRegistered<SandboxManager>()) {
        // Sandboxed run (isolated PRoot when installed): output lands
        // at once.
        final result = await Get.find<SandboxManager>().run(
          shellCmd,
          workDir: workingDir.value.isEmpty ? null : workingDir.value,
          timeout: timeout ?? const Duration(seconds: 60),
        );
        if (_stopRequested) {
          _stopRequested = false;
          _append(const TerminalLine('(stopped)', isError: true));
          lastExitCode.value = -1;
          AppLogService.trailAction('terminal run stopped by user');
          return -1;
        }
        final parsed = tracked
            ? parseCwdMarker(result.stdout, marker)
            : (clean: result.stdout, cwd: '');
        final parsedErr = tracked
            ? parseCwdMarker(result.stderr, marker)
            : (clean: result.stderr, cwd: '');
        for (final line in const LineSplitter().convert(parsed.clean)) {
          if (line.isEmpty) continue;
          shownChars += line.length;
          _append(TerminalLine(SandboxService.redactSecrets(line)));
        }
        for (final line in const LineSplitter().convert(parsedErr.clean)) {
          if (line.isEmpty) continue;
          shownChars += line.length;
          _append(
              TerminalLine(SandboxService.redactSecrets(line), isError: true));
        }
        if (result.timedOut) {
          _append(const TerminalLine('(timed out)', isError: true));
        }
        exitCode = result.exitCode;
        _adoptCwd(parsed.cwd);
      } else {
        // Direct host run with live streaming (tests + fallback).
        final out = await _runDirect(
          shellCmd,
          rawCmd: raw,
          timeout: timeout,
          tracked: tracked,
          marker: marker,
        );
        exitCode = out.exitCode;
        shownChars = out.shownChars;
      }
      lastExitCode.value = exitCode;
      // Terminal lane: first token only, secrets scrubbed — never the
      // full command line.
      final head = SandboxService.redactSecrets(cmd
          .split(RegExp(r'\s+'))
          .firstWhere((t) => t.isNotEmpty, orElse: () => 'cmd'));
      AppLogService.trailAction('terminal $head exit $exitCode');
      if (shownChars == 0 && exitCode != 0) {
        _append(
            TerminalLine('Process exited with code $exitCode', isError: true));
      }
      _append(TerminalLine('[exit $exitCode]', isError: exitCode != 0));
      return exitCode;
    } finally {
      isRunning.value = false;
      _stashActive();
    }
  }

  /// Export the current session transcript as plain text.
  String exportTranscript() {
    final emu = emulator;
    final body = emu != null
        ? emu.plainText(maxLines: 5000)
        : lines.map((l) => l.text).join('\n');
    final buf = StringBuffer();
    buf.writeln('CubicLM Terminal — Session: ${activeSessionId.value}');
    buf.writeln('Working directory: ${workingDir.value}');
    buf.writeln('Exported: ${DateTime.now()}');
    buf.writeln('─' * 50);
    buf.write(body);
    buf.writeln();
    return buf.toString();
  }

  /// Detect `cd` commands and resolve the target directory.
  static bool _isCdCommand(String cmd) {
    final parts = cmd.split(RegExp(r'\s+'));
    return parts.isNotEmpty && parts[0] == 'cd';
  }

  String? _resolveCdTarget(String cmd) {
    final parts = cmd.split(RegExp(r'\s+'));
    String target;
    if (parts.length < 2 || parts[1] == '~') {
      // cd alone or cd ~ goes home
      target = Platform.environment['HOME'] ??
          Platform.environment['USERPROFILE'] ??
          workingDir.value;
    } else {
      target = parts[1];
    }
    // Resolve relative to current working dir
    if (!target.startsWith('/') && !target.contains(r':')) {
      final base = workingDir.value.isEmpty
          ? (Platform.environment['PWD'] ?? '.')
          : workingDir.value;
      target = '$base${Platform.pathSeparator}$target';
    }
    // Normalize
    try {
      final dir = Directory(target);
      return dir.path;
    } catch (_) {
      return null;
    }
  }

  /// Adopt a marker-reported cwd: host paths must exist (validated);
  /// guest paths (sandboxed runs) are trusted when absolute — the marker
  /// carries a per-run random suffix, like the reference app. The legacy
  /// `cd` parser stays as the fallback. Never throws.
  Future<void> _adoptCwd(String cwd) async {
    try {
      if (cwd.isEmpty || cwd == workingDir.value) return;
      if (await setWorkingDir(cwd)) return;
      if (!cwd.startsWith('/')) return;
      workingDir.value = cwd;
      _stateFor(activeSessionId.value).workingDir = cwd;
      _persist(activeSessionId.value, _stateFor(activeSessionId.value));
    } catch (_) {}
  }

  /// Send a line to the running process's stdin (reference-app `onInput`
  /// parity). True when delivered — only possible on direct host runs;
  /// sandboxed one-shot runs have no live stdin.
  bool sendInput(String text) {
    try {
      final proc = _process;
      if (proc == null) return false;
      proc.stdin.writeln(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<({int exitCode, int shownChars})> _runDirect(
    String cmd, {
    required String rawCmd,
    Duration? timeout,
    bool tracked = false,
    String marker = '',
  }) async {
    final parts = buildShellParts(cmd);
    // Watch apt-family commands for interactive [Y/n] prompts (the static
    // -y injection covers most cases; this is the live backstop).
    final lowerRaw = rawCmd.toLowerCase();
    final watchConfirm = !Platform.isWindows &&
        RegExp(r'(^|[;&|]\s*)(sudo\s+)?(apt|apt-get|dpkg)\b')
            .hasMatch(lowerRaw);
    var autoConfirmed = false;
    var tail = '';
    var shownChars = 0;
    final rawBuf = StringBuffer();
    void handleLine(String line, {required bool isError}) {
      rawBuf.writeln(line);
      if (tracked && marker.isNotEmpty && line.startsWith(marker)) return;
      if (line.isEmpty) return;
      shownChars += line.length;
      _append(
          TerminalLine(SandboxService.redactSecrets(line), isError: isError));
      if (watchConfirm && !autoConfirmed) {
        tail = '$tail\n$line';
        if (tail.length > 500) tail = tail.substring(tail.length - 500);
        if (looksLikeConfirmPrompt(tail)) {
          autoConfirmed = true;
          try {
            _process?.stdin.writeln('y');
          } catch (_) {}
        }
      }
    }

    try {
      _process = await Process.start(
        parts[0],
        parts.sublist(1),
        workingDirectory: workingDir.value.isEmpty ? null : workingDir.value,
        runInShell: false,
      );
      final proc = _process!;
      final stdoutSub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => handleLine(line, isError: false));
      final stderrSub = proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => handleLine(line, isError: true));
      int exitCode;
      try {
        if (timeout == null) {
          exitCode = await proc.exitCode;
        } else {
          exitCode = await proc.exitCode.timeout(timeout, onTimeout: () {
            kill();
            return -1;
          });
        }
      } finally {
        await stdoutSub.cancel();
        await stderrSub.cancel();
      }
      if (tracked && marker.isNotEmpty) {
        final parsed = parseCwdMarker(rawBuf.toString(), marker);
        await _adoptCwd(parsed.cwd);
      }
      return (exitCode: exitCode, shownChars: shownChars);
    } on ProcessException catch (e) {
      _append(TerminalLine('Failed to start: ${e.message}', isError: true));
      return (exitCode: -1, shownChars: shownChars);
    } catch (e) {
      _append(TerminalLine('Error: $e', isError: true));
      return (exitCode: -1, shownChars: shownChars);
    } finally {
      _process = null;
    }
  }

  /// Interrupt the foreground process (SIGINT — reference-app parity):
  /// REPLs and prompts exit, the shell itself usually survives. Unlike
  /// [kill], never escalates. Falls back to terminate where SIGINT is
  /// unsupported. No-op without a live direct process.
  void interrupt() {
    final proc = _process;
    if (proc == null) return;
    try {
      proc.kill(ProcessSignal.sigint);
    } catch (_) {
      try {
        proc.kill();
      } catch (_) {}
    }
  }

  /// Kill the running process: SIGTERM first, SIGKILL after 400 ms
  /// (reference-app destroy → destroyForcibly parity). For sandboxed
  /// one-shot runs (no live handle) arms [_stopRequested] so the late
  /// result is discarded with a `(stopped)` note instead.
  void kill() {
    _stopRequested = true;
    final proc = _process;
    if (proc == null) return;
    try {
      proc.kill();
    } catch (_) {
      return;
    }
    Future.delayed(const Duration(milliseconds: 400), () {
      try {
        if (_process == proc) proc.kill(ProcessSignal.sigkill);
      } catch (_) {}
    });
  }

  /// Clear the active session's output. Refused while a command runs
  /// (reference-app parity).
  void clear() {
    if (isRunning.value) return;
    lines.clear();
    final emu = emulator;
    if (emu != null) {
      final wasAlt = emu.inAltScreen;
      emu.clear();
      // Redraw the live prompt if a shell is attached. Never inject
      // Ctrl+L into a full-screen app. A pipe-backed shell has no
      // readline, so nudge it with an empty line instead.
      if (_persistentAvailable && !wasAlt) {
        if (isPty) {
          writeRaw('\x0c');
        } else {
          _shell?.write('\n');
        }
      }
    }
    previewUrl.value = null;
    _stashActive();
  }

  /// Clear every session transcript (reference-app "Clear terminal
  /// history" parity): output lines go, command history stays — exactly
  /// like the reference app, which keeps its 50-command history.
  /// Refused while a command runs. Never throws.
  void clearAll() {
    if (isRunning.value) return;
    try {
      for (final entry in _sessions.entries) {
        entry.value.lines.clear();
      }
      lines.clear();
      final emu = emulator;
      if (emu != null) {
        final wasAlt = emu.inAltScreen;
        emu.clear();
        if (_persistentAvailable && !wasAlt) {
          if (isPty) {
            writeRaw('\x0c');
          } else {
            _shell?.write('\n');
          }
        }
      }
      previewUrl.value = null;
      _stashActive();
    } catch (_) {}
  }

}
