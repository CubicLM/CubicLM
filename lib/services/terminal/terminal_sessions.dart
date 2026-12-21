part of 'terminal_service.dart';

extension TerminalSessions on TerminalService {
  /// Switch to another session (persists the current one first).
  Future<void> switchSession(String id) async {
    final target = id.isEmpty ? TerminalService.defaultSessionId : id;
    if (target == activeSessionId.value && _sessions.containsKey(target)) {
      return;
    }
    _stashActive();
    activeSessionId.value = target;
    if (!_sessions.containsKey(target)) _loadSession(target);
    _mirror(target);
    // Detection is per-run, not persisted.
    previewUrl.value = null;
    // Persistent shell is per-session: the old one dies with the switch;
    // the view re-enables for the new session's cwd.
    await disablePersistentShell();
  }

  /// Create a fresh ad-hoc session and return its id (persisted).
  Future<String> createCustomSession() async {
    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    customSessionIds.add(id);
    await _hive?.setSetting(
        'terminal_custom_sessions', customSessionIds.toList());
    _loadSession(id);
    return id;
  }

  /// Close a custom session: switch away if active, drop its state
  /// and persisted transcript/history.
  Future<void> closeCustomSession(String id) async {
    if (!customSessionIds.contains(id)) return;
    customSessionIds.remove(id);
    await _hive?.setSetting(
        'terminal_custom_sessions', customSessionIds.toList());
    if (activeSessionId.value == id) {
      await switchSession(TerminalService.defaultSessionId);
    }
    _sessions.remove(id);
    await _hive?.deleteSetting('terminal_transcript_$id');
    await _hive?.deleteSetting('terminal_history_$id');
    await _hive?.deleteSetting('terminal_cwd_$id');
  }

  void _stashActive() {
    final id = activeSessionId.value;
    final st = _stateFor(id);
    st.lines
      ..clear()
      ..addAll(lines);
    st.history
      ..clear()
      ..addAll(history);
    st.workingDir = workingDir.value;
    st.lastExitCode = lastExitCode.value;
    _persist(id, st);
  }

  void _mirror(String id) {
    final st = _stateFor(id);
    lines.assignAll(st.lines);
    history.assignAll(st.history);
    workingDir.value = st.workingDir;
    lastExitCode.value = st.lastExitCode;
  }

  void _loadSession(String id) {
    final hive = _hive;
    final st = _stateFor(id);
    if (hive == null) return;
    try {
      st.workingDir =
          hive.getSetting<String>('terminal_cwd_$id', defaultValue: '') ?? '';
      final rawLines = hive.getSetting<List>('terminal_transcript_$id');
      if (rawLines != null) {
        st.lines
          ..clear()
          ..addAll(rawLines
              .map(TerminalLine.fromMap)
              .whereType<TerminalLine>()
              .take(TerminalService.maxPersistedLines));
      }
      final rawHistory = hive.getSetting<List>('terminal_history_$id');
      if (rawHistory != null) {
        st.history
          ..clear()
          ..addAll(rawHistory.map((e) => e.toString()).take(TerminalService.maxHistory));
      }
    } catch (_) {}
    if (id == activeSessionId.value) _mirror(id);
  }

  void _persist(String id, _SessionState st) {
    final hive = _hive;
    if (hive == null) return;
    try {
      hive.setSetting('terminal_cwd_$id', st.workingDir);
      hive.setSetting(
        'terminal_transcript_$id',
        st.lines
            .skip(st.lines.length > TerminalService.maxPersistedLines
                ? st.lines.length - TerminalService.maxPersistedLines
                : 0)
            .map((l) => l.toMap())
            .toList(),
      );
      hive.setSetting('terminal_history_$id', st.history.toList());
    } catch (_) {}
  }

  // ── Execution ────────────────────────────────────────────────────

}
