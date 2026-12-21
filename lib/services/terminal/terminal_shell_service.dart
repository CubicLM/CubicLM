part of 'terminal_service.dart';

extension TerminalShellService on TerminalService {
  /// Set the working directory (must exist). Persists per session.
  Future<bool> setWorkingDir(String path) async {
    try {
      if (path.isEmpty) return false;
      final dir = Directory(path);
      if (!await dir.exists()) return false;
      workingDir.value = dir.path;
      _stateFor(activeSessionId.value).workingDir = dir.path;
      _persist(activeSessionId.value, _stateFor(activeSessionId.value));
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Persistent session (Termux parity) ─────────────────────────

  /// Try to upgrade the active session to a persistent interactive
  /// shell. Returns true when live. Android prefers the PRoot guest
  /// (same argv/env as the native one-shot runner); desktop uses the
  /// host shell. Never throws — on failure the session stays one-shot.
  Future<bool> enablePersistentShell({
    String? cwd,
    int cols = 80,
    int rows = 24,
  }) async {
    try {
      final sessionId = activeSessionId.value;
      final base = cwd ?? workingDir.value;
      final dir = base.isNotEmpty ? base : await _defaultCwd();
      String? prootRoot;
      String? prootTmp;
      String? nativeLibDir;
      if (!kIsWeb && Platform.isAndroid) {
        prootRoot = await _prootRoot();
        if (prootRoot == null) return false;
        nativeLibDir = await ProotBackend.nativeLibraryDir();
        try {
          final tmp = await getTemporaryDirectory();
          prootTmp = tmp.path;
        } catch (_) {}
      }
      final shell = ShellSession();
      shell.onPlainOutput = _scanForUrls;
      if (prootRoot != null) {
        await _ensureOpenShim(prootRoot);
        _startOpenUrlPoll(
          dir,
          historyPath: '$prootRoot/ubuntu/root/.bash_history',
        );
      }
      shell.onExit.add(() {
        if (identical(_shell, shell)) {
          _shellSessionId = null;
          persistentMode.value = false;
          sessionBackendLabel.value = '';
          shellTitle.value = '';
          _titleWorker?.dispose();
          _titleWorker = null;
          _lastEmulator = shell.emulator;
          // Keep the transcript available to export/persistence.
          _adoptEmulatorTranscript(shell.emulator, sessionId);
        }
      });
      final ok = await shell.start(
        cwd: dir,
        prootRoot: prootRoot,
        prootTmpDir: prootTmp,
        nativeLibDir: nativeLibDir,
        cols: cols,
        rows: rows,
      );
      if (!ok) {
        return false;
      }
      final old = _shell;
      final oldId = _shellSessionId;
      _shell = null;
      _shellSessionId = null;
      if (old != null && oldId != null) {
        _adoptEmulatorTranscript(old.emulator, oldId);
      }
      await old?.stop();
      _shell = shell;
      _shellSessionId = sessionId;
      _lastEmulator = shell.emulator;
      shellTitle.value = shell.title.value;
      _titleWorker?.dispose();
      _titleWorker = ever<String>(shell.title, (t) => shellTitle.value = t);
      persistentMode.value = shell.isAlive;
      sessionBackendLabel.value = shell.isAlive
          ? '${shell.backend.value == ShellSessionBackend.prootUbuntu ? 'PRoot Ubuntu' : 'Host shell'}'
              '${shell.isPty ? ' · PTY' : ''}'
          : '';
      return shell.isAlive;
    } catch (_) {
      return false;
    }
  }

  /// Mirror the emulator's visible output into the persisted line list
  /// (used by export and the legacy fallback view). [sessionId] is the
  /// session that owned the shell — never the session active *now*, which
  /// may have changed while the old shell was shutting down.
  void _adoptEmulatorTranscript(TerminalEmulator emu, String sessionId) {
    try {
      final text = emu.plainText(maxLines: TerminalService.maxLines);
      if (text.isEmpty) return;
      final parsed = const LineSplitter()
          .convert(text)
          .map((l) => TerminalLine(l, keepAnsi: false))
          .toList();
      final st = _stateFor(sessionId);
      st.lines
        ..clear()
        ..addAll(parsed);
      if (sessionId == activeSessionId.value) {
        lines.assignAll(parsed);
      }
      _persist(sessionId, st);
    } catch (_) {}
  }

  /// Resize the live terminal grid (orientation change, keyboard show).
  void resizeTerminal(int cols, int rows) {
    _shell?.resize(cols, rows);
  }

  Future<String> _defaultCwd() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      return docs.path;
    } catch (_) {
      return '';
    }
  }

  Future<String?> _prootRoot() async {
    try {
      if (!Get.isRegistered<RuntimeInstaller>()) return null;
      return await Get.find<RuntimeInstaller>().runtimeRootPath();
    } catch (_) {
      return null;
    }
  }

  /// Submit one command line. Blocked commands never reach the shell;
  /// high-risk ones return [SubmitVerdict.needsConfirm] so the view can
  /// ask once (the shell itself is NOT gated per-command). Pass
  /// [confirmed] after the user approves a high-risk line.
  SubmitVerdict submitCommand(String cmd, {bool confirmed = false}) {
    final raw = cmd.trim();
    if (raw.isEmpty) return SubmitVerdict.empty;
    if (!_persistentAvailable) return SubmitVerdict.fallback;
    final blocked = SandboxService.isCommandBlocked(raw);
    if (blocked != null) {
      lines.add(TerminalLine('Blocked: $blocked', isError: true));
      AppLogService.trailAction('terminal blocked ($blocked)');
      return SubmitVerdict.blocked;
    }
    if (!confirmed &&
        SandboxService.classifyCommand(raw).risk == CommandRisk.high) {
      return SubmitVerdict.needsConfirm;
    }
    _append(TerminalLine(raw, isCommand: true));
    _pushHistory(raw);
    previewUrl.value =
        findServerUrlFromCommand(withAutoConfirm(raw)) ?? previewUrl.value;
    // A pipe-backed shell has no tty echo; show the typed line in the
    // emulator ourselves. A PTY shell echoes it natively.
    if (_shell != null && !_shell!.isPty) {
      _shell!.emulator.feed('$raw\r\n');
    }
    _shell?.submitLine(withAutoConfirm(raw));
    return SubmitVerdict.sent;
  }

  bool get _persistentAvailable =>
      persistentMode.value && _shell?.isAlive == true;

  /// Raw stdin writes for key handling (TAB/arrows/CTRL/ALT). Only in
  /// persistent mode; one-shot sessions ignore them.
  void writeRaw(String s) {
    if (_persistentAvailable) _shell?.write(s);
  }

  void sendCtrlKey(int letter) {
    if (_persistentAvailable) _shell?.sendCtrl(letter);
  }

  /// Kill the foreground process (^C) in persistent mode.
  void sendInterrupt() {
    if (_persistentAvailable) _shell?.sendCtrl('c'.codeUnitAt(0));
  }

  /// Tear down the persistent shell (one-shot mode resumes). With
  /// [keepScreen] the final grid stays visible behind a "shell ended"
  /// bar; without it the emulator is dropped for a clean restart/switch.
  Future<void> disablePersistentShell({bool keepScreen = false}) async {
    _stopOpenUrlPoll();
    authUrl.value = null;
    _titleWorker?.dispose();
    _titleWorker = null;
    final old = _shell;
    final oldId = _shellSessionId;
    _shell = null;
    _shellSessionId = null;
    await old?.stop();
    if (old != null && oldId != null) {
      _adoptEmulatorTranscript(old.emulator, oldId);
    }
    _lastEmulator = keepScreen ? old?.emulator : null;
    persistentMode.value = false;
    sessionBackendLabel.value = '';
    shellTitle.value = '';
  }

}
