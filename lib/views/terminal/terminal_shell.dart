part of 'terminal_view.dart';

extension _TerminalShell on _TerminalViewState {
  Future<void> _ensureShell({bool force = false}) async {
    if (_startingShell) return;
    if (!force && term.emulator != null) return;
    if (!force && _autoStartTried) return;
    _autoStartTried = true;
    final grid = _estimateGrid();
    _applyState(() {
      _startingShell = true;
      _shellError = '';
    });
    final ok = await term.enablePersistentShell(
      cols: grid.cols,
      rows: grid.rows,
    );
    if (!mounted) return;
    _applyState(() {
      _startingShell = false;
      if (!ok) {
        _shellError = Platform.isAndroid
            ? 'Persistent shell unavailable. Install the PRoot Ubuntu runtime '
                'from Toolkit → Runtime, then retry. One-shot commands still work.'
            : 'Persistent shell unavailable. One-shot commands still work.';
      }
    });
    if (ok) {
      term.emulator?.maxScrollback = _scrollback;
      term.emulator?.bindPalette(_palette);
      term.emulator?.setCursorStyle(_cursorStyle);
      term.resizeTerminal(grid.cols, grid.rows);
    }
  }

  Future<void> _restartShell() async {
    await term.disablePersistentShell();
    if (!mounted) return;
    _applyState(() => _shellError = '');
    await _ensureShell(force: true);
  }

  Future<void> _switchSession(String id) async {
    Navigator.of(context).maybePop();
    if (id == term.activeSessionId.value) return;
    await term.switchSession(id);
    if (!mounted) return;
    _applyState(() {
      _autoStartTried = false;
      _shellError = '';
    });
    await _ensureShell(force: true);
  }

  void _resizeTerminal(int cols, int rows) {
    term.resizeTerminal(cols, rows);
  }

  // ── Input ────────────────────────────────────────────────────────

  /// setState escape hatch for extension parts (same library).
  void _applyState(VoidCallback fn) => _applyState(fn);

  void _focusKeyboard() {
    if (!term.isPty) return;
    _rawFocus.requestFocus();
  }

}
