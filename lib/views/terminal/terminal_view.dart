/// CubicLM Terminal — a Termux-grade terminal screen.
///
/// Persistent PTY shell (PRoot Ubuntu on Android, host bash on desktop)
/// rendered by a real VT100/xterm emulator, with the exact Termux color
/// palette, extra keys, sticky CTRL/ALT, sessions, search, selection and
/// a pure-black UI. Falls back to one-shot commands when a persistent
/// shell is unavailable.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/agent_workspace.dart';
import '../../services/hive_service.dart';
import '../../services/security/sandbox_service.dart';
import '../../services/terminal/ansi_parser.dart';
import '../../services/terminal/terminal_emulator.dart';
import '../../services/terminal/terminal_service.dart';
import '../../services/terminal/terminal_theme.dart';
import '../../utils/export_file.dart';
import 'terminal_console.dart';

part 'terminal_actions.dart';
part 'terminal_appearance.dart';
part 'terminal_bars.dart';
part 'terminal_sessions.dart';

class TerminalView extends StatefulWidget {
  const TerminalView({super.key});

  @override
  State<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<TerminalView>
    with WidgetsBindingObserver {
  late final TerminalService term;
  final _consoleKey = GlobalKey<TerminalConsoleState>();
  final _legacyScroll = ScrollController();
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _raw = TextEditingController();
  final _rawFocus = FocusNode();

  late final Worker _scrollWorker;

  bool _startingShell = false;
  bool _autoStartTried = false;
  String _shellError = '';

  String _themeId = 'termux';
  double _fontSize = 12.5;
  TerminalCursorStyle _cursorStyle = TerminalCursorStyle.block;
  int _scrollback = 5000;

  bool _ctrlArmed = false;
  bool _altArmed = false;
  bool _shiftArmed = false;
  String _rawSent = '';
  int _histIndex = -1;

  /// The live color table (OSC-mutable) shared by emulator and renderer.
  late final TerminalPalette _palette;

  TerminalPalette get _theme => _palette;
  Color get _accent => _theme.colors[2];

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  @override
  void initState() {
    super.initState();
    term = Get.isRegistered<TerminalService>()
        ? Get.find<TerminalService>()
        : Get.put(TerminalService());
    _loadSettings();
    _palette = TerminalPalette(TerminalTheme.byId(_themeId));
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _scrollWorker = ever<List<TerminalLine>>(term.lines, (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_legacyScroll.hasClients) return;
        try {
          _legacyScroll.jumpTo(_legacyScroll.position.maxScrollExtent);
        } catch (_) {}
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureShell());
  }

  void _loadSettings() {
    final hive = _hive;
    if (hive == null) return;
    try {
      _themeId =
          hive.getSetting<String>('terminal_theme', defaultValue: 'termux') ??
              'termux';
      _fontSize =
          hive.getSetting<double>('terminal_font_size', defaultValue: 12.5) ??
              12.5;
      _scrollback =
          hive.getSetting<int>('terminal_scrollback', defaultValue: 5000) ??
              5000;
      final cursor =
          hive.getSetting<String>('terminal_cursor', defaultValue: 'block') ??
              'block';
      _cursorStyle = switch (cursor) {
        'underline' => TerminalCursorStyle.underline,
        'bar' => TerminalCursorStyle.bar,
        _ => TerminalCursorStyle.block,
      };
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // xterm focus reporting (DEC 1004): vim/tmux/neovim use these to
    // pause redraws or commit swap files while the app is in the
    // background, exactly like Termux.
    final emu = term.emulator;
    if (emu == null) return;
    if (state == AppLifecycleState.resumed) {
      emu.sendFocusEvent(true);
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      emu.sendFocusEvent(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _scrollWorker.dispose();
    _legacyScroll.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _raw.dispose();
    _rawFocus.dispose();
    super.dispose();
  }

  // ── Shell lifecycle ──────────────────────────────────────────────

  ({int cols, int rows}) _estimateGrid() {
    final size = MediaQuery.sizeOf(context);
    final cellW = (_fontSize * 0.61).clamp(5.0, 20.0);
    final rowH = (_fontSize * 1.35).clamp(10.0, 40.0);
    final width = size.width - 16;
    final height = size.height - 240;
    return (
      cols: (width / cellW).floor().clamp(20, 300),
      rows: (height / rowH).floor().clamp(8, 200),
    );
  }

  Future<void> _ensureShell({bool force = false}) async {
    if (_startingShell) return;
    if (!force && term.emulator != null) return;
    if (!force && _autoStartTried) return;
    _autoStartTried = true;
    final grid = _estimateGrid();
    setState(() {
      _startingShell = true;
      _shellError = '';
    });
    final ok = await term.enablePersistentShell(
      cols: grid.cols,
      rows: grid.rows,
    );
    if (!mounted) return;
    setState(() {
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
    setState(() => _shellError = '');
    await _ensureShell(force: true);
  }

  Future<void> _switchSession(String id) async {
    Navigator.of(context).maybePop();
    if (id == term.activeSessionId.value) return;
    await term.switchSession(id);
    if (!mounted) return;
    setState(() {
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
  void _applyState(VoidCallback fn) => setState(fn);

  void _focusKeyboard() {
    if (!term.isPty) return;
    _rawFocus.requestFocus();
  }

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
    if (mounted) setState(() {});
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
    if (mounted) setState(() {});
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

  @override
  Widget build(BuildContext context) {
    final theme = _theme;
    return Scaffold(
      backgroundColor: theme.background,
      drawer: _sessionsDrawer(theme),
      appBar: AppBar(
        backgroundColor: theme.background,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        shape: const Border(
          bottom: BorderSide(color: Color(0xFF1B1B1B)),
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleSpacing: 0,
        title: Obx(() {
          final title = term.shellTitle.value;
          return Row(
            children: [
              Icon(Icons.terminal_rounded, size: 18, color: theme.colors[2]),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title.isEmpty ? 'Terminal' : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (term.persistentMode.value)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: theme.colors[2],
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          );
        }),
        actions: [
          IconButton(
            tooltip: 'Find',
            icon: const Icon(Icons.search_rounded,
                size: 21, color: Colors.white),
            onPressed: () => _consoleKey.currentState?.openSearch(),
          ),
          IconButton(
            tooltip: 'Appearance',
            icon: const Icon(Icons.palette_outlined,
                size: 21, color: Colors.white),
            onPressed: () => _openSettings(),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded,
                size: 21, color: Colors.white),
            onSelected: (value) {
              switch (value) {
                case 'export':
                  unawaited(_exportToFile());
                case 'copyall':
                  unawaited(_copyAll());
                case 'clear':
                  term.clear();
                case 'copy':
                  unawaited(_copyScreen());
                case 'restart':
                  unawaited(_restartShell());
                case 'stop':
                  unawaited(term.disablePersistentShell(keepScreen: true));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'export', child: Text('Export transcript')),
              const PopupMenuItem(
                  value: 'copyall', child: Text('Copy all scrollback')),
              const PopupMenuItem(value: 'copy', child: Text('Copy screen')),
              const PopupMenuItem(
                  value: 'clear', child: Text('Clear terminal')),
              const PopupMenuDivider(),
              const PopupMenuItem(
                  value: 'restart', child: Text('Restart shell')),
              const PopupMenuItem(value: 'stop', child: Text('Stop shell')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Obx(() {
          final emu = term.emulator;
          final running = term.persistentMode.value;
          return Column(
            children: [
              _statusBar(theme),
              if (term.previewUrl.value != null &&
                  term.previewUrl.value!.isNotEmpty)
                _previewChip(theme, term.previewUrl.value!),
              if (term.authUrl.value != null &&
                  term.authUrl.value!.isNotEmpty)
                _authChip(theme, term.authUrl.value!),
              Expanded(
                child: _startingShell && emu == null
                    ? _startingView(theme)
                    : emu != null
                        ? TerminalConsole(
                            key: _consoleKey,
                            emulator: emu,
                            palette: theme,
                            fontSize: _fontSize,
                            cursorStyle: emu.cursorStyle,
                            showCursor: running,
                            onResize: _resizeTerminal,
                            onCopied: (text) =>
                                _toast('Copied ${text.length} characters'),
                            onTap: _focusKeyboard,
                            onLinkTap: (url) => unawaited(_openLink(url)),
                          )
                        : _legacyConsole(theme),
              ),
              if (emu != null && !running) _endedBar(theme),
              if (emu != null) _quickBar(theme),
              if (emu != null && !term.isPty && running) _pipeInputBar(theme),
              if (emu == null) _legacyInputBar(theme),
              if (emu != null && term.isPty) _extraKeys(theme),
              _hiddenInput(),
            ],
          );
        }),
      ),
    );
  }

  Widget _hiddenInput() {
    return SizedBox(
      width: 1,
      height: 1,
      child: Opacity(
        opacity: 0.01,
        child: TextField(
          controller: _raw,
          focusNode: _rawFocus,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          smartDashesType: SmartDashesType.disabled,
          smartQuotesType: SmartQuotesType.disabled,
          maxLines: 1,
          showCursor: false,
          style: const TextStyle(color: Colors.transparent, fontSize: 1),
          decoration: const InputDecoration(
            border: InputBorder.none,
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: _onRawChanged,
          onSubmitted: _onRawSubmitted,
        ),
      ),
    );
  }

  // ── Pipe / legacy input ──────────────────────────────────────────

  Widget _pipeInputBar(TerminalPalette theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: const BoxDecoration(
        color: Color(0xFF080808),
        border: Border(top: BorderSide(color: Color(0xFF1B1B1B))),
      ),
      child: Row(
        children: [
          Text(
            '\$ ',
            style: GoogleFonts.firaCode(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: theme.colors[2],
            ),
          ),
          Expanded(
            child: TextField(
              controller: _input,
              focusNode: _inputFocus,
              style:
                  GoogleFonts.firaCode(fontSize: 13, color: theme.foreground),
              cursorColor: theme.cursor,
              decoration: const InputDecoration(
                hintText: 'command…',
                hintStyle: TextStyle(color: Color(0xFF5A5A5A)),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => _runLegacy(),
            ),
          ),
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history_rounded, size: 18),
            onPressed: () => _walkHistory(true),
          ),
          IconButton(
            tooltip: 'Run',
            icon: Icon(Icons.play_arrow_rounded, color: theme.colors[2]),
            onPressed: _runLegacy,
          ),
        ],
      ),
    );
  }

  Widget _legacyInputBar(TerminalPalette theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: const BoxDecoration(
        color: Color(0xFF080808),
        border: Border(top: BorderSide(color: Color(0xFF1B1B1B))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_shellError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 13, color: theme.colors[3]),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _shellError,
                      style: GoogleFonts.firaCode(
                          fontSize: 10, color: const Color(0xFFB0A070)),
                    ),
                  ),
                  TextButton(
                    onPressed: _restartShell,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 26),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: theme.colors[2],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Obx(() {
                final cwd = term.workingDir.value;
                final short = cwd.isEmpty ? '~' : compactPromptPath(cwd);
                return Flexible(
                  child: Text(
                    '\$ $short ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: theme.colors[2],
                    ),
                  ),
                );
              }),
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _inputFocus,
                  style: GoogleFonts.firaCode(
                      fontSize: 13, color: theme.foreground),
                  cursorColor: theme.cursor,
                  decoration: const InputDecoration(
                    hintText: 'command…',
                    hintStyle: TextStyle(color: Color(0xFF5A5A5A)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  onSubmitted: (_) => _runLegacy(),
                ),
              ),
              IconButton(
                tooltip: 'History',
                icon: const Icon(Icons.history_rounded, size: 18),
                onPressed: () => _walkHistory(true),
              ),
              Obx(() => term.isRunning.value
                  ? IconButton(
                      tooltip: 'Kill',
                      icon: Icon(Icons.stop_rounded, color: theme.colors[1]),
                      onPressed: term.kill,
                    )
                  : IconButton(
                      tooltip: 'Run',
                      icon: Icon(Icons.play_arrow_rounded,
                          color: theme.colors[2]),
                      onPressed: _runLegacy,
                    )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legacyConsole(TerminalPalette theme) {
    return Container(
      color: theme.background,
      child: Obx(() {
        if (term.lines.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'CubicLM Terminal ready.\nType a shell command below.',
              style: GoogleFonts.firaCode(
                fontSize: 12,
                height: 1.5,
                color: const Color(0xFF6E7681),
              ),
            ),
          );
        }
        return ListView.builder(
          controller: _legacyScroll,
          padding: const EdgeInsets.all(12),
          itemCount: term.lines.length,
          itemBuilder: (context, i) {
            final line = term.lines[i];
            final text = line.text.isEmpty ? ' ' : line.text;
            // Legacy/session lines arrive as plain text (ANSI was
            // stripped at append), so color by meaning — errors red,
            // warnings amber, success green, task lines dimmed — the
            // way a real terminal renders them, not one flat color.
            final List<TextSpan> spans;
            if (line.isCommand) {
              spans = [
                TextSpan(
                    text: text,
                    style: TextStyle(
                        color: theme.colors[2],
                        fontWeight: FontWeight.bold))
              ];
            } else if (line.isError) {
              spans = [
                TextSpan(
                    text: text,
                    style: TextStyle(
                        color: theme.colors[1],
                        fontWeight: FontWeight.bold))
              ];
            } else {
              spans = styledLogSpans(text, base: theme.foreground);
            }
            return SelectableText.rich(
              TextSpan(
                style: GoogleFonts.firaCode(fontSize: _fontSize, height: 1.45),
                children: spans,
              ),
            );
          },
        );
      }),
    );
  }

  // ── Drawer ───────────────────────────────────────────────────────

}
