/// Agent Workspace — Terminal tab.
///
/// A real interactive terminal, not a command log: [AgentTerminalPane]
/// runs a persistent PTY shell (PRoot Ubuntu on Android, host shell on
/// desktop) started inside the selected project directory, rendered by
/// the Termux-grade xterm emulator. `cd`, history, env vars, background
/// jobs and full-screen apps all behave exactly like the standalone
/// Terminal screen — the difference is only the starting directory and
/// the session id (`agent-<projectId>`), so project terminals never
/// trample the global one.
part of 'agent_workspace_view.dart';

extension _AgentWorkspaceTerminal on _AgentWorkspaceViewState {
  /// Resolve the project's host directory for the shell's cwd.
  void _syncTerminalCwd() {
    final pid = controller.projectId.value;
    if (pid == null || pid.isEmpty) {
      if (_termCwd != null) {
        _termCwd = null;
      }
      _termCwdProject = null;
      return;
    }
    if (_termCwdProject == pid) return;
    _termCwdProject = pid;
    _termCwd = null;
    final ws = Get.isRegistered<AgentWorkspaceService>()
        ? Get.find<AgentWorkspaceService>()
        : null;
    if (ws == null) return;
    ws.dirFor(pid).then((dir) {
      if (!mounted || _termCwdProject != pid) return;
      _refresh(() => _termCwd = dir.path);
    }).catchError((_) {
      if (!mounted || _termCwdProject != pid) return;
      // Unresolvable project dir: boot the shell in its default cwd
      // instead of leaving the tab on a spinner.
      _refresh(() => _termCwd = '');
    });
  }

  Widget _terminalPane(BuildContext context, bool isDark) {
    _syncTerminalCwd();
    final pid = controller.projectId.value;
    // Wait for the project directory before booting the shell: starting
    // in the wrong cwd would leave every later command there.
    if (pid != null && pid.isNotEmpty && _termCwd == null) {
      return const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          color: isDark ? const Color(0xFF16161E) : const Color(0xFFF0F0F5),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _termActionChip('Ctrl+C', () => _termHandle.sendCommand('\x03')),
                const SizedBox(width: 6),
                _termActionChip('Ctrl+D', () => _termHandle.sendCommand('\x04')),
                const SizedBox(width: 6),
                _termActionChip('clear', () => _termHandle.sendCommand('clear\n')),
                const SizedBox(width: 6),
                _termActionChip('ls -la', () => _termHandle.sendCommand('ls -la\n')),
                const SizedBox(width: 6),
                _termActionChip('git status', () => _termHandle.sendCommand('git status\n')),
                const SizedBox(width: 6),
                _termActionChip('npm test', () => _termHandle.sendCommand('npm test\n')),
              ],
            ),
          ),
        ),
        if (pid == null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            color: const Color(0xFF101014),
            child: Row(
              children: [
                const Icon(LucideIcons.info, size: 13, color: Color(0xFF8A8A96)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No project selected — this shell is a scratch session. '
                    'Pick a project to start it inside that folder.',
                    style: GoogleFonts.firaCode(
                        fontSize: 10.5, color: const Color(0xFF8A8A96)),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: AgentTerminalPane(
            projectId: pid,
            cwd: _termCwd ?? '',
            controller: _termHandle,
            onCopied: (text) => AppSnackbar.showTop(
                  'Copied',
                  text.length > 60 ? '${text.length} characters' : text,
                ),
            onOpenUrl: (url) => _openPreviewUrl(url),
          ),
        ),
      ],
    );
  }

  Widget _termActionChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          style: GoogleFonts.firaCode(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Dt.accent,
          ),
        ),
      ),
    );
  }

  Future<void> _openPreviewUrl(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// Run a one-off command in the project terminal (used by `!cmd`).
  void _runInTerminal(String command) {
    _tabs.animateTo(2);
    _termHandle.sendCommand(command);
  }
}
