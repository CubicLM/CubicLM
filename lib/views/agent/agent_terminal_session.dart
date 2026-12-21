part of 'agent_terminal_pane.dart';

extension _AgentTerminalSession on _AgentTerminalPaneState {
  String _readThemeId() {
    try {
      if (Get.isRegistered<HiveService>()) {
        return Get.find<HiveService>()
                .getSetting<String>('terminal_theme', defaultValue: 'termux') ??
            'termux';
      }
    } catch (_) {}
    return 'termux';
  }

  double _readFontSize() {
    try {
      if (Get.isRegistered<HiveService>()) {
        return Get.find<HiveService>()
                .getSetting<double>('terminal_font_size', defaultValue: 12.5) ??
            12.5;
      }
    } catch (_) {}
    return 12.5;
  }

  // ── Boot ─────────────────────────────────────────────────────────

  Future<void> _boot({bool force = false}) async {
    if (!mounted) return;
    try {
      _term = Get.isRegistered<TerminalService>()
          ? Get.find<TerminalService>()
          : Get.put(TerminalService());
    } catch (_) {
      _applyState(() {
        _starting = false;
        _ready = false;
        _booted = true;
        _error = 'Terminal service unavailable.';
      });
      widget.controller?._flush(this);
      return;
    }
    final term = _term!;

    // Same session already live → keep the running shell untouched.
    if (!force &&
        term.activeSessionId.value == _sessionId &&
        term.persistentMode.value &&
        term.emulator != null) {
      term.emulator?.bindPalette(_palette);
      _applyState(() {
        _starting = false;
        _ready = true;
        _booted = true;
        _error = '';
      });
      widget.controller?._flush(this);
      return;
    }

    _applyState(() {
      _starting = true;
      _error = '';
    });

    try {
      if (term.activeSessionId.value != _sessionId) {
        await term.switchSession(_sessionId);
      }
      // Jail the one-shot fallback to the project directory too.
      if (widget.cwd.isNotEmpty) {
        await term.setWorkingDir(widget.cwd);
      }
      final ok = await term.enablePersistentShell(
        cwd: widget.cwd.isEmpty ? null : widget.cwd,
        cols: 100,
        rows: 30,
      );
      if (!mounted) return;
      term.emulator?.bindPalette(_palette);
      _applyState(() {
        _starting = false;
        _ready = ok;
        _booted = true;
        _error = ok
            ? ''
            : 'No PTY available — running one-shot commands in the '
                'sandbox instead.';
      });
      widget.controller?._flush(this);
      if (ok) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
      }
    } catch (e) {
      if (!mounted) return;
      _applyState(() {
        _starting = false;
        _ready = false;
        _booted = true;
        _error = 'Could not start the shell: $e';
      });
      widget.controller?._flush(this);
    }
  }

  Future<void> _restart() async {
    try {
      await _term?.disablePersistentShell();
    } catch (_) {}
    if (!mounted) return;
    await _boot(force: true);
  }

  // ── Input ────────────────────────────────────────────────────────

  void _focus() {
    if (!mounted) return;
    if (_term?.isPty == true) {
      _rawFocus.requestFocus();
    }
  }

  void _write(String text) {
    if (text.isEmpty) return;
    final term = _term;
    if (term == null) return;
    if (!term.isPty) {
      // Pipe-backed shell: type into the visible command line instead.
      _pipeInput(text);
      return;
    }
    if (_ctrlArmed) {
      _ctrlArmed = false;
      term.writeRaw(TermuxKeys.ctrl(text));
    } else if (_altArmed) {
      _altArmed = false;
      term.writeRaw('\x1b$text');
    } else if (_shiftArmed) {
      _shiftArmed = false;
      term.writeRaw(text.toUpperCase());
    } else {
      term.writeRaw(text);
    }
    if (mounted) _applyState(() {});
  }

  void _send(String seq) {
    if (seq.isEmpty) return;
    // Readline/history/editing keys change the shell's input line without
    // going through the hidden text field, so drop the mirrored text.
    _resetRawMirror();
    _term?.writeRaw(seq);
    if (mounted) _applyState(() {});
  }

  /// Readline/history/editing keys change the shell's input line without
  /// going through the hidden text field, so drop the mirrored text.
  /// Otherwise the next soft-keyboard edit would replay stale characters.
  void _resetRawMirror() {
    if (_rawSent.isEmpty && _raw.text.isEmpty) return;
    _rawSent = '';
    _raw.value = const TextEditingValue();
  }

  /// Sticky modifiers apply to exactly one key, then disarm.
  ({bool shift, bool alt, bool ctrl}) _takeModifiers() {
    final mods = (shift: _shiftArmed, alt: _altArmed, ctrl: _ctrlArmed);
    _shiftArmed = false;
    _altArmed = false;
    _ctrlArmed = false;
    return mods;
  }

  void _onRawChanged(String value) {
    final term = _term;
    if (term == null || !term.isPty) return;
    final composing = _raw.value.composing;
    if (composing.isValid && !composing.isCollapsed) return;
    if (value.length > _rawSent.length && value.startsWith(_rawSent)) {
      _write(value.substring(_rawSent.length));
    } else if (value.length < _rawSent.length && _rawSent.startsWith(value)) {
      final removed = _rawSent.length - value.length;
      for (var i = 0; i < removed; i++) {
        term.writeRaw('\x7f');
      }
    } else if (value != _rawSent) {
      for (var i = 0; i < _rawSent.length; i++) {
        term.writeRaw('\x7f');
      }
      _write(value);
    }
    _rawSent = value;
    if (value.length > 200) {
      _rawSent = '';
      _raw.value = const TextEditingValue();
    }
  }

  void _onRawSubmitted(String _) {
    final term = _term;
    if (term == null) return;
    if (term.isPty) {
      term.writeRaw('\r');
      _resetRawMirror();
      _focus();
    } else {
      final line = _raw.text;
      _raw.clear();
      _rawSent = '';
      _sendLine(line);
    }
  }

  bool _onHardwareKey(KeyEvent event) {
    final term = _term;
    if (term == null || !term.isPty) return false;
    if (!mounted) return false;
    if (!_rawFocus.hasFocus) return false;
    if (event is KeyUpEvent) return true;
    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final app = _emulator?.applicationCursorKeys ?? false;

    String? seq;
    if (key == LogicalKeyboardKey.arrowUp) {
      seq = TermuxKeys.arrow('A', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      seq = TermuxKeys.arrow('B', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      seq = TermuxKeys.arrow('C', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      seq = TermuxKeys.arrow('D', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.home) {
      seq = TermuxKeys.homeEnd('H', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.end) {
      seq = TermuxKeys.homeEnd('F', cursorApp: app, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.pageUp) {
      seq = TermuxKeys.tilde(5, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.pageDown) {
      seq = TermuxKeys.tilde(6, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.insert) {
      seq = TermuxKeys.tilde(2, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.delete) {
      seq = TermuxKeys.tilde(3, shift: shift, alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.escape) {
      seq = '\x1b';
    } else if (key == LogicalKeyboardKey.tab) {
      seq = TermuxKeys.tab(shift: shift);
    } else if (key == LogicalKeyboardKey.backspace) {
      seq = TermuxKeys.backspace(alt: alt, ctrl: ctrl);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      seq = TermuxKeys.enter(
        alt: alt,
        keypadApp: _emulator?.applicationKeypad ?? false,
        numpad: key == LogicalKeyboardKey.numpadEnter,
      );
    } else {
      for (var n = 1; n <= 12; n++) {
        if (key == _fKey(n)) {
          seq = TermuxKeys.functionKey(n,
              shift: shift, alt: alt, ctrl: ctrl);
          break;
        }
      }
    }

    if (seq != null) {
      _send(seq);
      return true;
    }

    if (ctrl && !alt) {
      final ch = event.character;
      if (ch != null && ch.isNotEmpty) {
        _send(TermuxKeys.ctrl(ch));
        return true;
      }
      if (key == LogicalKeyboardKey.space) {
        _send('\x00');
        return true;
      }
    }
    if (alt && !ctrl) {
      final ch = event.character;
      if (ch != null && ch.isNotEmpty) {
        _send('\x1b$ch');
        return true;
      }
    }
    return false;
  }

  static LogicalKeyboardKey _fKey(int n) => switch (n) {
        1 => LogicalKeyboardKey.f1,
        2 => LogicalKeyboardKey.f2,
        3 => LogicalKeyboardKey.f3,
        4 => LogicalKeyboardKey.f4,
        5 => LogicalKeyboardKey.f5,
        6 => LogicalKeyboardKey.f6,
        7 => LogicalKeyboardKey.f7,
        8 => LogicalKeyboardKey.f8,
        9 => LogicalKeyboardKey.f9,
        10 => LogicalKeyboardKey.f10,
        11 => LogicalKeyboardKey.f11,
        _ => LogicalKeyboardKey.f12,
      };

  // ── Commands ─────────────────────────────────────────────────────

  /// Send one full line into the live shell (adds Enter). Used by the
  /// chat composer's `!command` escape and the quick-run chips.
  void _sendLine(String command) {
    final cmd = command.trim();
    if (cmd.isEmpty) return;
    final term = _term;
    if (term == null) return;
    // The command is injected outside the hidden field; drop its mirror so
    // the next soft-keyboard edit starts from a clean line.
    _resetRawMirror();
    if (term.persistentMode.value) {
      final verdict = term.submitCommand(cmd);
      if (verdict == SubmitVerdict.needsConfirm) {
        _confirmRisky(cmd);
      } else if (verdict == SubmitVerdict.fallback) {
        // Shell died between frames — the sandboxed one-shot runner
        // still applies the same block list.
        unawaited(_runOneShot(cmd));
      }
    } else {
      unawaited(_runOneShot(cmd));
    }
    _focus();
  }

  Future<void> _confirmRisky(String cmd) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Run this command?'),
        content: Text(
          '$cmd\n\nIt is classified as high risk. It will run inside '
          '${widget.cwd.isEmpty ? 'the sandbox' : widget.cwd}.',
          style: GoogleFonts.firaCode(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Run')),
        ],
      ),
    );
    if (ok == true) _term?.submitCommand(cmd, confirmed: true);
  }

  Future<void> _runOneShot(String cmd) async {
    final term = _term;
    if (term == null) return;
    if (widget.cwd.isNotEmpty) {
      await term.setWorkingDir(widget.cwd);
    }
    await term.runCommand(cmd, timeout: const Duration(seconds: 300));
  }

  /// Pipe fallback: keep an editable line, submit on Enter.
  void _pipeInput(String text) {
    _pipe.text += text;
    _pipe.selection =
        TextSelection.collapsed(offset: _pipe.text.length);
    _applyState(() {});
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null || text.isEmpty) return;
      final term = _term;
      if (term == null) return;
      if (term.isPty) {
        if (term.emulator?.bracketedPaste == true) {
          term.writeRaw('\x1b[200~$text\x1b[201~');
        } else {
          term.writeRaw(text.replaceAll('\r\n', '\n').replaceAll('\n', '\r'));
        }
        _resetRawMirror();
      } else {
        _pipeInput(text);
      }
      _focus();
    } catch (_) {}
  }
}
