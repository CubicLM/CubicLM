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
import '../../theme/design_tokens.dart';
import 'package:google_fonts/google_fonts.dart';

part 'terminal_actions.dart';
part 'terminal_appearance.dart';
part 'terminal_bars.dart';
part 'terminal_sessions.dart';
part 'terminal_input.dart';
part 'terminal_legacy.dart';
part 'terminal_shell.dart';
part 'terminal_widgets.dart';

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
                  style: appFont(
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

}
