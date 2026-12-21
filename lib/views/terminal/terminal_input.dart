part of 'terminal_view.dart';

extension _TerminalInput on _TerminalViewState {
  void _writeText(String text) {
    if (text.isEmpty) return;
    // A pipe-backed shell has no tty: type into the visible input line
    // instead of writing straight to stdin.
    if (!term.isPty) {
      _insertIntoInput(text);
      return;
    }
    if (_ctrlArmed) {
      _ctrlArmed = false;
      for (final ch in text.split('')) {
        term.writeRaw(TermuxKeys.ctrl(ch));
      }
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

  void _insertIntoInput(String text) {
    final value = _input.value;
    final sel = value.selection;
    final start =
        sel.isValid ? sel.start.clamp(0, value.text.length) : value.text.length;
    final end =
        sel.isValid ? sel.end.clamp(0, value.text.length) : value.text.length;
    final next = value.text.replaceRange(start, end, text);
    _input.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    _inputFocus.requestFocus();
  }

  void _sendChar(String ch) {
    _writeText(ch);
    _focusKeyboard();
  }

  /// Sticky modifiers apply to exactly one key, then disarm themselves.
  ({bool shift, bool alt, bool ctrl}) _takeModifiers() {
    final mods = (shift: _shiftArmed, alt: _altArmed, ctrl: _ctrlArmed);
    _shiftArmed = false;
    _altArmed = false;
    _ctrlArmed = false;
    return mods;
  }

  void _sendSpecial(String id) {
    final m = _takeModifiers();
    final cursorApp = term.emulator?.applicationCursorKeys ?? false;
    String? seq;
    switch (id) {
      case 'esc':
        seq = '\x1b';
      case 'tab':
        seq = TermuxKeys.tab(shift: m.shift);
      case 'backspace':
        seq = TermuxKeys.backspace(alt: m.alt, ctrl: m.ctrl);
      case 'enter':
        seq = TermuxKeys.enter(alt: m.alt);
      case 'up':
        seq = TermuxKeys.arrow('A',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'down':
        seq = TermuxKeys.arrow('B',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'right':
        seq = TermuxKeys.arrow('C',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'left':
        seq = TermuxKeys.arrow('D',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'home':
        seq = TermuxKeys.homeEnd('H',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'end':
        seq = TermuxKeys.homeEnd('F',
            cursorApp: cursorApp, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'pgup':
        seq = TermuxKeys.tilde(5, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'pgdn':
        seq = TermuxKeys.tilde(6, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'insert':
        seq = TermuxKeys.tilde(2, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'delete':
        seq = TermuxKeys.tilde(3, shift: m.shift, alt: m.alt, ctrl: m.ctrl);
      case 'ctrl-c':
        seq = '\x03';
      default:
        if (id.startsWith('f')) {
          final n = int.tryParse(id.substring(1));
          if (n == null || n < 1 || n > 12) return;
          seq = TermuxKeys.functionKey(n,
              shift: m.shift, alt: m.alt, ctrl: m.ctrl);
        } else {
          return;
        }
    }
    if (seq.isEmpty) return;
    _resetRawMirror();
    term.writeRaw(seq);
    if (mounted) _applyState(() {});
    _focusKeyboard();
  }

  /// Readline/history/editing keys change the shell's input line without
  /// going through the hidden text field, so drop the mirrored text.
  /// Otherwise the next soft-keyboard edit would replay stale characters.
  void _resetRawMirror() {
    if (_rawSent.isEmpty && _raw.text.isEmpty) return;
    _rawSent = '';
    _raw.value = const TextEditingValue();
  }

  void _onRawChanged(String value) {
    if (!term.isPty) return;
    final composing = _raw.value.composing;
    if (composing.isValid && !composing.isCollapsed) return;
    if (value.length > _rawSent.length && value.startsWith(_rawSent)) {
      _writeText(value.substring(_rawSent.length));
    } else if (value.length < _rawSent.length && _rawSent.startsWith(value)) {
      final removed = _rawSent.length - value.length;
      for (var i = 0; i < removed; i++) {
        term.writeRaw('\x7f');
      }
    } else if (value != _rawSent) {
      for (var i = 0; i < _rawSent.length; i++) {
        term.writeRaw('\x7f');
      }
      _writeText(value);
    }
    _rawSent = value;
    if (value.length > 200) {
      _rawSent = '';
      _raw.value = const TextEditingValue();
    }
  }

  void _onRawSubmitted(String _) {
    term.writeRaw('\r');
    _resetRawMirror();
    _focusKeyboard();
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null || text.isEmpty) return;
      final clean = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
      if (!term.isPty) {
        _insertIntoInput(clean.replaceAll('\n', ' '));
        return;
      }
      if (term.emulator?.bracketedPaste == true) {
        term.writeRaw('\x1b[200~$clean\x1b[201~');
      } else {
        term.writeRaw(clean);
      }
    } catch (_) {}
    _focusKeyboard();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    if (_inputFocus.hasFocus) return false;
    if (_consoleKey.currentState?.isSearching == true) return false;
    // Special keys must reach the shell even while the hidden IME field
    // owns focus (the normal state): otherwise physical arrows/PageUp/
    // Tab/Esc/Ctrl+C would only move a 1×1 invisible cursor instead of
    // driving readline or vim. Plain text still flows through the field
    // so the on-screen keyboard keeps its mirror in sync.
    if (!term.isPty) return false;

    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed;
    final alt = kb.isAltPressed;
    final shift = kb.isShiftPressed;
    final key = event.logicalKey;

    if (ctrl && shift && key == LogicalKeyboardKey.keyC) {
      unawaited(_copyScreen());
      return true;
    }
    if (ctrl && shift && key == LogicalKeyboardKey.keyV) {
      unawaited(_paste());
      return true;
    }

    final emu = term.emulator;
    final cursorApp = emu?.applicationCursorKeys ?? false;
    final keypadApp = emu?.applicationKeypad ?? false;
    final meta = kb.isMetaPressed;

    String arrow(String l) => TermuxKeys.arrow(l,
        cursorApp: cursorApp, shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    String tilde(int n) =>
        TermuxKeys.tilde(n, shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    String fkey(int n) => TermuxKeys.functionKey(n,
        shift: shift, alt: alt, ctrl: ctrl, meta: meta);

    String? seq;
    if (key == LogicalKeyboardKey.arrowUp) seq = arrow('A');
    if (key == LogicalKeyboardKey.arrowDown) seq = arrow('B');
    if (key == LogicalKeyboardKey.arrowRight) seq = arrow('C');
    if (key == LogicalKeyboardKey.arrowLeft) seq = arrow('D');
    if (key == LogicalKeyboardKey.home) {
      seq = TermuxKeys.homeEnd('H',
          cursorApp: cursorApp, shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    }
    if (key == LogicalKeyboardKey.end) {
      seq = TermuxKeys.homeEnd('F',
          cursorApp: cursorApp, shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    }
    if (key == LogicalKeyboardKey.pageUp) seq = tilde(5);
    if (key == LogicalKeyboardKey.pageDown) seq = tilde(6);
    if (key == LogicalKeyboardKey.insert) seq = tilde(2);
    if (key == LogicalKeyboardKey.delete) seq = tilde(3);
    if (key == LogicalKeyboardKey.escape) seq = '\x1b';
    if (key == LogicalKeyboardKey.tab) seq = TermuxKeys.tab(shift: shift);
    if (key == LogicalKeyboardKey.printScreen) seq = '\x1b[32~';
    if (key == LogicalKeyboardKey.pause) seq = '\x1b[34~';
    for (var n = 1; n <= 12; n++) {
      if (key == _fKeys[n - 1]) seq = fkey(n);
    }

    // Application keypad (DECNKM / ?66): SS3 sequences for the numpad.
    if (keypadApp) {
      for (var d = 0; d <= 9; d++) {
        if (key == _numKeys[d]) seq = TermuxKeys.keypadApplication['$d'];
      }
      if (key == LogicalKeyboardKey.numpadAdd) {
        seq = TermuxKeys.keypadApplication['+'];
      }
      if (key == LogicalKeyboardKey.numpadSubtract) {
        seq = TermuxKeys.keypadApplication['-'];
      }
      if (key == LogicalKeyboardKey.numpadMultiply) {
        seq = TermuxKeys.keypadApplication['*'];
      }
      if (key == LogicalKeyboardKey.numpadDivide) {
        seq = TermuxKeys.keypadApplication['/'];
      }
      if (key == LogicalKeyboardKey.numpadDecimal) {
        seq = TermuxKeys.keypadApplication['.'];
      }
      if (key == LogicalKeyboardKey.numpadEqual) {
        seq = TermuxKeys.keypadApplication['='];
      }
    }
    if (key == LogicalKeyboardKey.numpadEnter) {
      if (_rawFocus.hasFocus) return false;
      _resetRawMirror();
      term.writeRaw(keypadApp ? '\x1bOM' : '\n');
      return true;
    }

    if (key == LogicalKeyboardKey.enter) {
      if (_rawFocus.hasFocus) return false;
      _resetRawMirror();
      term.writeRaw(TermuxKeys.enter(alt: alt));
      return true;
    }
    if (key == LogicalKeyboardKey.backspace) {
      if (_rawFocus.hasFocus && _rawSent.isNotEmpty) return false;
      _resetRawMirror();
      term.writeRaw(TermuxKeys.backspace(alt: alt, ctrl: ctrl));
      return true;
    }
    if (seq != null && seq.isNotEmpty) {
      _resetRawMirror();
      term.writeRaw(seq);
      return true;
    }

    if (ctrl && !alt) {
      final ch = _letterFor(key, event);
      if (ch != null) {
        _resetRawMirror();
        term.writeRaw(TermuxKeys.ctrl(ch));
        return true;
      }
      if (key == LogicalKeyboardKey.space) {
        _resetRawMirror();
        term.writeRaw('\x00');
        return true;
      }
    }
    if (alt && !ctrl) {
      final ch = _letterFor(key, event);
      if (ch != null) {
        _resetRawMirror();
        term.writeRaw('\x1b$ch');
        return true;
      }
    }

    if (!ctrl && !alt && !_rawFocus.hasFocus) {
      final ch = event.character;
      if (ch != null && ch.isNotEmpty && ch.codeUnitAt(0) >= 32) {
        term.writeRaw(ch);
        return true;
      }
    }
    return false;
  }

  static const _fKeys = [
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  ];

  static const _numKeys = [
    LogicalKeyboardKey.numpad0,
    LogicalKeyboardKey.numpad1,
    LogicalKeyboardKey.numpad2,
    LogicalKeyboardKey.numpad3,
    LogicalKeyboardKey.numpad4,
    LogicalKeyboardKey.numpad5,
    LogicalKeyboardKey.numpad6,
    LogicalKeyboardKey.numpad7,
    LogicalKeyboardKey.numpad8,
    LogicalKeyboardKey.numpad9,
  ];

  String? _letterFor(LogicalKeyboardKey key, KeyEvent event) {
    final label = key.keyLabel;
    if (label.length == 1) {
      final code = label.toUpperCase().codeUnitAt(0);
      if (code >= 65 && code <= 90) return label;
    }
    final ch = event.character;
    if (ch != null && ch.length == 1) {
      final code = ch.toUpperCase().codeUnitAt(0);
      if (code >= 65 && code <= 90) return ch;
    }
    return null;
  }

  // ── Legacy (one-shot) mode ───────────────────────────────────────

}
