/// Agent Workspace — embedded Termux-grade terminal.
///
/// This is the real thing, not a command log: a persistent shell (PRoot
/// Ubuntu on Android, host bash/zsh on desktop) rendered by the same
/// VT100/xterm emulator the Terminal screen uses, with the exact Termux
/// palette, PTY-backed stdin, sticky CTRL/ALT/SHIFT, arrows, function
/// keys, paste, and full-screen app support (vim, htop, nano).
///
/// One session per project (`agent-<projectId>`), started in the project
/// directory, so `cd`, env vars, history and background jobs survive tab
/// switches exactly like OpenCode/Claude Code desktop terminals.
///
/// When a PTY cannot be created (no PRoot on a locked-down device, no
/// `script` on a stripped host) the pane falls back to the sandboxed
/// one-shot runner and says so in the status strip.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/hive_service.dart';
import '../../services/terminal/terminal_emulator.dart';
import '../../services/terminal/terminal_service.dart';
import '../../services/terminal/terminal_theme.dart';
import '../terminal/terminal_console.dart';

/// Terminal palette accents (Termux ANSI) used by the chrome.
const _kTermBg = Color(0xFF000000);
const _kTermChrome = Color(0xFF101014);
const _kTermLine = Color(0xFF232329);
const _kTermText = Color(0xFFD8D8DE);
const _kTermDim = Color(0xFF8A8A96);
const _kTermGreen = Color(0xFF4E9A06);
const _kTermRed = Color(0xFFCC0000);

class AgentTerminalPane extends StatefulWidget {
  const AgentTerminalPane({
    super.key,
    required this.projectId,
    required this.cwd,
    this.onCopied,
    this.onOpenUrl,
    this.controller,
  });

  /// Project the session belongs to (null = scratch session).
  final String? projectId;

  /// Host path the shell starts in (project directory).
  final String cwd;

  final void Function(String text)? onCopied;
  final void Function(String url)? onOpenUrl;

  /// Optional external handle so the chat composer can push `!cmd` lines
  /// into the live terminal.
  final AgentTerminalHandle? controller;

  @override
  State<AgentTerminalPane> createState() => _AgentTerminalPaneState();
}

/// Imperative bridge so other panes can type into the live terminal.
class AgentTerminalHandle {
  _AgentTerminalPaneState? _state;
  final List<String> _pending = [];

  bool get isReady => _state?._ready ?? false;

  /// Send a full command line (adds Enter) into the live shell. Queued
  /// when the terminal tab has not been built/booted yet, so `!cmd` from
  /// the chat composer never gets dropped.
  void sendCommand(String command) {
    final s = _state;
    if (s == null || !s._booted) {
      _pending.add(command);
      return;
    }
    s._sendLine(command);
  }

  /// Focus the terminal keyboard.
  void focus() => _state?._focus();

  void _attach(_AgentTerminalPaneState state) {
    _state = state;
  }

  void _detach(_AgentTerminalPaneState state) {
    if (identical(_state, state)) _state = null;
  }

  void _flush(_AgentTerminalPaneState state) {
    if (_pending.isEmpty) return;
    final queued = List<String>.from(_pending);
    _pending.clear();
    for (final cmd in queued) {
      state._sendLine(cmd);
    }
  }
}

class _AgentTerminalPaneState extends State<AgentTerminalPane> {
  TerminalService? _term;
  late final TerminalPalette _palette;
  late String _sessionId;

  final _raw = TextEditingController();
  final _rawFocus = FocusNode();
  final _scroll = ScrollController();
  String _rawSent = '';

  bool _ctrlArmed = false;
  bool _altArmed = false;
  bool _shiftArmed = false;
  bool _starting = true;
  bool _ready = false;
  bool _booted = false;
  String _error = '';
  double _fontSize = 12.5;

  TerminalService? get term => _term;
  TerminalEmulator? get _emulator => _term?.emulator;

  @override
  void initState() {
    super.initState();
    _sessionId = 'agent-${widget.projectId ?? 'scratch'}';
    _palette = TerminalPalette(TerminalTheme.byId(_readThemeId()));
    _fontSize = _readFontSize();
    widget.controller?._attach(this);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  @override
  void didUpdateWidget(covariant AgentTerminalPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectId != widget.projectId) {
      // Different project = different session; boot the new one.
      _sessionId = 'agent-${widget.projectId ?? 'scratch'}';
      _ready = false;
      _starting = true;
      _error = '';
      WidgetsBinding.instance.addPostFrameCallback((_) => _boot(force: true));
    } else if (oldWidget.cwd != widget.cwd &&
        widget.cwd.isNotEmpty &&
        _ready) {
      // The project directory resolved after the shell booted (cmd.exe
      // cannot `cd` with POSIX quoting), so restart inside it.
      WidgetsBinding.instance.addPostFrameCallback((_) => _boot(force: true));
    }
    if (oldWidget.controller != widget.controller) {
      widget.controller?._attach(this);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    widget.controller?._detach(this);
    _raw.dispose();
    _rawFocus.dispose();
    _pipe.dispose();
    _scroll.dispose();
    super.dispose();
  }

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
      setState(() {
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
      setState(() {
        _starting = false;
        _ready = true;
        _booted = true;
        _error = '';
      });
      widget.controller?._flush(this);
      return;
    }

    setState(() {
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
      setState(() {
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
      setState(() {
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
    if (mounted) setState(() {});
  }

  void _send(String seq) {
    if (seq.isEmpty) return;
    // Readline/history/editing keys change the shell's input line without
    // going through the hidden text field, so drop the mirrored text.
    _resetRawMirror();
    _term?.writeRaw(seq);
    if (mounted) setState(() {});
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
  final _pipe = TextEditingController();
  void _pipeInput(String text) {
    _pipe.text += text;
    _pipe.selection =
        TextSelection.collapsed(offset: _pipe.text.length);
    setState(() {});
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

  // ── UI ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final term = _term;
    return Container(
      color: _kTermBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _statusStrip(term),
          Expanded(
            child: _starting
                ? _startingView()
                : (_ready && term?.emulator != null)
                    ? _console(term!)
                    : _fallback(term),
          ),
          // Pipe-backed shells (Windows cmd.exe, no tty) have no echo:
          // give them the same visible command line the Terminal screen
          // uses instead of pretending raw stdin is a PTY.
          if (term != null && term.persistentMode.value && !term.isPty)
            _pipeBar(),
          _extraKeys(),
          _hiddenInput(),
        ],
      ),
    );
  }

  Widget _statusStrip(TerminalService? term) {
    final backend = term?.sessionBackendLabel.value ?? '';
    final pty = term?.isPty ?? false;
    final preview = term?.previewUrl.value;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: _kTermChrome,
        border: Border(bottom: BorderSide(color: _kTermLine)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.terminal, size: 13, color: _kTermDim),
          const SizedBox(width: 6),
          Text(
            'agent:${widget.projectId == null ? 'scratch' : 'session'}',
            style: GoogleFonts.firaCode(fontSize: 10.5, color: _kTermDim),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.cwd.isEmpty ? '~' : widget.cwd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.firaCode(fontSize: 10.5, color: _kTermDim),
            ),
          ),
          const SizedBox(width: 8),
          if (backend.isNotEmpty)
            _badge(
              backend,
              color: pty ? _kTermGreen : const Color(0xFFE9B949),
            ),
          if (preview != null && widget.onOpenUrl != null) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () => widget.onOpenUrl?.call(preview),
              child: _badge('open :${_portOf(preview)}',
                  color: const Color(0xFF3B82F6)),
            ),
          ],
          const Spacer(),
          IconButton(
            tooltip: 'Paste',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.clipboardPaste,
                size: 14, color: _kTermDim),
            onPressed: _paste,
          ),
          IconButton(
            tooltip: 'Clear',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.eraser, size: 14, color: _kTermDim),
            onPressed: () => _term?.clear(),
          ),
          IconButton(
            tooltip: 'Restart shell',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.refreshCw, size: 14, color: _kTermDim),
            onPressed: _restart,
          ),
        ],
      ),
    );
  }

  String _portOf(String url) {
    try {
      final u = Uri.parse(url);
      if (u.hasPort) return '${u.port}';
      return u.scheme == 'https' ? '443' : '80';
    } catch (_) {
      return '?';
    }
  }

  Widget _badge(String label, {required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: GoogleFonts.firaCode(fontSize: 9.5, color: color),
      ),
    );
  }

  Widget _startingView() {
    return const Center(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: _kTermDim),
      ),
    );
  }

  Widget _console(TerminalService term) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focus,
      child: TerminalConsole(
        emulator: term.emulator!,
        palette: _palette,
        fontSize: _fontSize,
        cursorStyle: TerminalCursorStyle.block,
        onResize: (c, r) => term.resizeTerminal(c, r),
        onCopied: (text) {
          Clipboard.setData(ClipboardData(text: text));
          widget.onCopied?.call(text);
        },
        onTap: _focus,
        onLinkTap: widget.onOpenUrl,
      ),
    );
  }

  /// One-shot fallback: same shell, no PTY — still colored, still
  /// streamed, still jailed to the project.
  Widget _fallback(TerminalService? term) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: const Color(0xFF1A1410),
            child: Text(
              _error,
              style: GoogleFonts.firaCode(fontSize: 10.5, color: _kTermDim),
            ),
          ),
        Expanded(
          child: Obx(() {
            final lines = term?.lines.toList() ?? const <TerminalLine>[];
            if (lines.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Type a command below — it runs in the sandbox with the '
                  'project as the working directory.',
                  style: GoogleFonts.firaCode(fontSize: 11, color: _kTermDim),
                ),
              );
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !_scroll.hasClients) return;
              try {
                _scroll.jumpTo(_scroll.position.maxScrollExtent);
              } catch (_) {}
            });
            return ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(10),
              itemCount: lines.length,
              itemBuilder: (context, i) {
                final l = lines[i];
                return SelectableText(
                  l.text,
                  style: GoogleFonts.firaCode(
                    fontSize: 11.5,
                    height: 1.5,
                    color: l.isCommand
                        ? _kTermText
                        : l.isError
                            ? _kTermRed
                            : _kTermText,
                  ),
                );
              },
            );
          }),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          decoration: const BoxDecoration(
            color: _kTermChrome,
            border: Border(top: BorderSide(color: _kTermLine)),
          ),
          child: Row(
            children: [
              const Text('\$',
                  style: TextStyle(
                      fontFamily: 'monospace', color: _kTermGreen)),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _pipe,
                  style: GoogleFonts.firaCode(
                      fontSize: 11.5, color: _kTermText),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (v) {
                    _pipe.clear();
                    _sendLine(v);
                  },
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'command…',
                    hintStyle:
                        TextStyle(fontFamily: 'monospace', color: _kTermDim),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.play_arrow_rounded,
                    size: 18, color: _kTermGreen),
                onPressed: () {
                  final v = _pipe.text;
                  _pipe.clear();
                  _sendLine(v);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Visible command line for pipe-backed shells (no tty echo).
  Widget _pipeBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: const BoxDecoration(
        color: _kTermChrome,
        border: Border(top: BorderSide(color: _kTermLine)),
      ),
      child: Row(
        children: [
          const Text('\$',
              style: TextStyle(fontFamily: 'monospace', color: _kTermGreen)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _pipe,
              style: GoogleFonts.firaCode(fontSize: 11.5, color: _kTermText),
              textInputAction: TextInputAction.send,
              onSubmitted: (v) {
                _pipe.clear();
                _sendLine(v);
              },
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'command…',
                hintStyle:
                    TextStyle(fontFamily: 'monospace', color: _kTermDim),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.play_arrow_rounded,
                size: 18, color: _kTermGreen),
            onPressed: () {
              final v = _pipe.text;
              _pipe.clear();
              _sendLine(v);
            },
          ),
        ],
      ),
    );
  }

  Widget _extraKeys() {
    final keys = <({String label, String? seq, VoidCallback? action})>[
      (label: 'ESC', seq: '\x1b', action: null),
      (label: 'TAB', seq: '\t', action: null),
      (label: '/', seq: '/', action: null),
      (label: '-', seq: '-', action: null),
      (label: '|', seq: '|', action: null),
      (
        label: 'CTRL',
        seq: null,
        action: () => setState(() {
          _ctrlArmed = !_ctrlArmed;
          if (_ctrlArmed) _altArmed = false;
        })
      ),
      (
        label: 'ALT',
        seq: null,
        action: () => setState(() {
          _altArmed = !_altArmed;
          if (_altArmed) _ctrlArmed = false;
        })
      ),
      (
        label: 'SHIFT',
        seq: null,
        action: () => setState(() {
          _shiftArmed = !_shiftArmed;
        })
      ),
      (label: '←', seq: null, action: () => _send(_arrow('D'))),
      (label: '↑', seq: null, action: () => _send(_arrow('A'))),
      (label: '↓', seq: null, action: () => _send(_arrow('B'))),
      (label: '→', seq: null, action: () => _send(_arrow('C'))),
      (
        label: '^C',
        seq: null,
        action: () {
          if (_term?.persistentMode.value == true) {
            _term?.sendInterrupt();
          } else {
            _send('\x03');
          }
        }
      ),
      (label: '^D', seq: '\x04', action: null),
      (label: '↵', seq: '\r', action: null),
    ];
    return Container(
      height: 38,
      decoration: const BoxDecoration(
        color: _kTermChrome,
        border: Border(top: BorderSide(color: _kTermLine)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        itemCount: keys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 5),
        itemBuilder: (context, i) {
          final k = keys[i];
          final active = (k.label == 'CTRL' && _ctrlArmed) ||
              (k.label == 'ALT' && _altArmed) ||
              (k.label == 'SHIFT' && _shiftArmed);
          return InkWell(
            onTap: () {
              if (k.action != null) {
                k.action!();
              } else if (k.seq != null) {
                final m = _takeModifiers();
                if (k.seq == '\x1b' || k.seq == '\t' || k.seq == '\r') {
                  _send(k.seq!);
                } else if (m.ctrl) {
                  _send(TermuxKeys.ctrl(k.seq!));
                } else if (m.alt) {
                  _send('\x1b${k.seq}');
                } else {
                  _send(k.seq!);
                }
              }
              _focus();
            },
            borderRadius: BorderRadius.circular(5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: active
                    ? _kTermGreen.withValues(alpha: 0.22)
                    : const Color(0xFF17171C),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: active ? _kTermGreen : _kTermLine,
                ),
              ),
              child: Text(
                k.label,
                style: GoogleFonts.firaCode(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? _kTermGreen : _kTermText,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _arrow(String letter) {
    final m = _takeModifiers();
    return TermuxKeys.arrow(
      letter,
      cursorApp: _emulator?.applicationCursorKeys ?? false,
      shift: m.shift,
      alt: m.alt,
      ctrl: m.ctrl,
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
}
