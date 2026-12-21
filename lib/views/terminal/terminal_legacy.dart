part of 'terminal_view.dart';

extension _TerminalLegacy on _TerminalViewState {
  void _runLegacy() {
    final cmd = _input.text.trim();
    if (cmd.isEmpty) return;
    if (term.isRunning.value) {
      term.sendInput(cmd);
      _input.clear();
      return;
    }
    if (term.persistentMode.value) {
      if (term.isPty) {
        term.writeRaw('$cmd\r');
        _input.clear();
        _histIndex = -1;
        _focusKeyboard();
        return;
      }
      _submitToShell(cmd);
      return;
    }
    final verdict = SandboxService.classifyCommand(cmd);
    if (verdict.risk == CommandRisk.high) {
      _confirmRun(cmd);
      return;
    }
    _launchLegacy(cmd);
  }

  /// Send a line to the persistent shell and handle the sandbox verdict.
  SubmitVerdict _submitToShell(String cmd, {bool confirmed = false}) {
    final verdict = term.submitCommand(cmd, confirmed: confirmed);
    switch (verdict) {
      case SubmitVerdict.sent:
        _input.clear();
        _histIndex = -1;
      case SubmitVerdict.blocked:
        _toast('Blocked by sandbox safety.');
      case SubmitVerdict.needsConfirm:
        _confirmRun(cmd);
      case SubmitVerdict.empty:
      case SubmitVerdict.fallback:
        break;
    }
    return verdict;
  }

  void _launchLegacy(String cmd) {
    _input.clear();
    _histIndex = -1;
    term.runCommand(cmd);
  }

  void _confirmRun(String cmd) {
    final preview = cmd.length > 300 ? '${cmd.substring(0, 300)}…' : cmd;
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Run this command?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                preview,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(fontSize: 11.5),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'High-risk commands always ask first. Catastrophic ones stay blocked.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: const Color(0xFF9AA0A6)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFCF6679)),
            onPressed: () {
              Get.back();
              if (term.persistentMode.value) {
                final verdict = _submitToShell(cmd, confirmed: true);
                if (verdict == SubmitVerdict.fallback) _launchLegacy(cmd);
              } else {
                _launchLegacy(cmd);
              }
            },
            child: const Text('Run'),
          ),
        ],
      ),
      name: 'terminal-confirm-run',
    );
  }

  void _walkHistory(bool older) {
    final h = term.history;
    if (h.isEmpty) return;
    if (older) {
      if (_histIndex < h.length - 1) _histIndex++;
    } else {
      if (_histIndex > 0) {
        _histIndex--;
      } else {
        _histIndex = -1;
        _input.clear();
        return;
      }
    }
    if (_histIndex >= 0) {
      _input.text = h[_histIndex];
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    }
  }


  // ── Build ────────────────────────────────────────────────────────

}
