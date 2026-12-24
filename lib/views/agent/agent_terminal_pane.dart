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
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/hive_service.dart';
import '../../services/terminal/terminal_emulator.dart';
import '../../services/terminal/terminal_service.dart';
import '../../services/terminal/terminal_theme.dart';
import '../terminal/terminal_console.dart';
import 'package:google_fonts/google_fonts.dart';

part 'agent_terminal_session.dart';
part 'agent_terminal_widgets.dart';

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

  final _pipe = TextEditingController();

  void _applyState(void Function() fn) => setState(fn);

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

}
