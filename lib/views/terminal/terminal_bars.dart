part of 'terminal_view.dart';

extension _TerminalBars on _TerminalViewState {
  Widget _statusBar(TerminalPalette theme) {
    return Obx(() {
      final label = term.sessionBackendLabel.value;
      final emu = term.emulator;
      final alive = term.persistentMode.value;
      final backend = label.isEmpty
          ? (_startingShell ? 'starting shell…' : 'one-shot mode')
          : label;
      final size = emu == null ? '' : '${emu.cols}×${emu.rows}';
      final cwd = term.workingDir.value;
      return Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: const BoxDecoration(
          color: Color(0xFF050505),
          border: Border(bottom: BorderSide(color: Color(0xFF1B1B1B))),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: alive ? theme.colors[2] : const Color(0xFF6E7681),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                backend,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFC8C8C8)),
              ),
            ),
            if (cwd.isNotEmpty) ...[
              const SizedBox(width: 8),
              const Text('·',
                  style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Text(
                  compactPromptPath(cwd),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5, color: const Color(0xFF9AA0A6)),
                ),
              ),
            ],
            const Spacer(),
            if (size.isNotEmpty)
              Text(
                size,
                style: GoogleFonts.firaCode(
                    fontSize: 10.5, color: const Color(0xFF9AA0A6)),
              ),
          ],
        ),
      );
    });
  }

  Widget _startingView(TerminalPalette theme) {
    return ColoredBox(
      color: theme.background,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: theme.colors[2],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Starting shell…',
              style:
                  GoogleFonts.firaCode(fontSize: 12, color: theme.foreground),
            ),
            const SizedBox(height: 4),
            Text(
              'PRoot Ubuntu · PTY',
              style: GoogleFonts.firaCode(
                  fontSize: 10.5, color: const Color(0xFF6E7681)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _endedBar(TerminalPalette theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      color: const Color(0xFF1A0E0E),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 14, color: theme.colors[1]),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _shellError.isEmpty ? 'Shell ended.' : _shellError,
              style: GoogleFonts.firaCode(
                  fontSize: 10.5, color: const Color(0xFFE6B0B0)),
            ),
          ),
          TextButton(
            onPressed: _restartShell,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 28),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Restart',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: theme.colors[2],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewChip(TerminalPalette theme, String url) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colors[2].withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: theme.colors[2].withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.language_rounded, size: 14, color: theme.colors[2]),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.firaCode(fontSize: 11, color: theme.colors[2]),
            ),
          ),
          GestureDetector(
            onTap: () async {
              try {
                await launchUrl(Uri.parse(url),
                    mode: LaunchMode.externalApplication);
              } catch (_) {}
            },
            child: Text(
              'Open',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: theme.colors[2],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            icon: const Icon(Icons.close_rounded, size: 14),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => term.previewUrl.value = null,
          ),
        ],
      ),
    );
  }

  /// CLI auth-flow chip: a URL printed by a tool (opencode/claude/gh
  /// login) or handed over by the xdg-open shim — tap to open it in
  /// the device browser and finish sign-in.
  Widget _authChip(TerminalPalette theme, String url) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colors[2].withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: theme.colors[2].withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.link_rounded, size: 14, color: theme.colors[2]),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Link detected — tap Open to continue',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: theme.colors[2]),
            ),
          ),
          GestureDetector(
            onTap: () => unawaited(_openLink(url)),
            child: Text(
              'Open',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: theme.colors[2],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            icon: const Icon(Icons.close_rounded, size: 14),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => term.authUrl.value = null,
          ),
        ],
      ),
    );
  }

  /// One-tap command bar above the extra keys: executes immediately.
  Widget _quickBar(TerminalPalette theme) {
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        color: Color(0xFF0A0A0A),
        border: Border(top: BorderSide(color: Color(0xFF1B1B1B))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(children: [
          for (final cmd in _quickCommands)
            GestureDetector(
              onTap: () => _runQuick(cmd),
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF262626)),
                ),
                child: Text(
                  cmd,
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5, color: const Color(0xFFC8C8C8)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  // ── Extra keys ───────────────────────────────────────────────────

  Widget _extraKeys(TerminalPalette theme) {
    final keys = <Widget>[
      _key(theme, 'ESC', () => _sendSpecial('esc')),
      _key(theme, 'TAB', () => _sendSpecial('tab')),
      _key(theme, 'CTRL', () {
        _applyState(() {
          _ctrlArmed = !_ctrlArmed;
          if (_ctrlArmed) {
            _altArmed = false;
            _shiftArmed = false;
          }
        });
      }, active: _ctrlArmed),
      _key(theme, 'ALT', () {
        _applyState(() {
          _altArmed = !_altArmed;
          if (_altArmed) {
            _ctrlArmed = false;
            _shiftArmed = false;
          }
        });
      }, active: _altArmed),
      _key(theme, 'SHIFT', () {
        _applyState(() {
          _shiftArmed = !_shiftArmed;
          if (_shiftArmed) {
            _ctrlArmed = false;
            _altArmed = false;
          }
        });
      }, active: _shiftArmed),
      _key(theme, '^C', () => _sendSpecial('ctrl-c')),
      _key(theme, '↑', () => _sendSpecial('up')),
      _key(theme, '↓', () => _sendSpecial('down')),
      _key(theme, '←', () => _sendSpecial('left')),
      _key(theme, '→', () => _sendSpecial('right')),
      _key(theme, 'HOME', () => _sendSpecial('home')),
      _key(theme, 'END', () => _sendSpecial('end')),
      _key(theme, 'PGUP', () => _sendSpecial('pgup')),
      _key(theme, 'PGDN', () => _sendSpecial('pgdn')),
      _key(theme, 'INS', () => _sendSpecial('insert')),
      _key(theme, 'DEL', () => _sendSpecial('delete')),
      for (var n = 1; n <= 4; n++)
        _key(theme, 'F$n', () => _sendSpecial('f$n')),
      _key(theme, '⌫', () => _sendSpecial('backspace')),
      _key(theme, '⏎', () => _sendSpecial('enter')),
      for (final ch in const [
        '|',
        '~',
        '/',
        '-',
        '_',
        ':',
        ';',
        '&',
        '*',
        r'$',
        '#',
        '"',
        "'",
        '(',
        ')',
        '<',
        '>',
        '=',
        '+',
        '!',
        '?',
        r'\',
        '@',
        '%',
        '^',
        ',',
        '.',
      ])
        _key(theme, ch, () => _sendChar(ch)),
      _key(theme, 'PASTE', () => unawaited(_paste())),
      _key(theme, '⌨', () {
        if (_rawFocus.hasFocus) {
          _rawFocus.unfocus();
        } else {
          _rawFocus.requestFocus();
        }
        _applyState(() {});
      }, active: _rawFocus.hasFocus),
    ];
    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xFF080808),
        border: Border(top: BorderSide(color: Color(0xFF1B1B1B))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(children: keys),
      ),
    );
  }

  Widget _key(
    TerminalPalette theme,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 34),
        margin: const EdgeInsets.only(right: 5),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? theme.colors[2].withValues(alpha: 0.18)
              : const Color(0xFF151515),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? theme.colors[2] : const Color(0xFF2A2A2A),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.firaCode(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? theme.colors[2] : const Color(0xFFD6D6D6),
          ),
        ),
      ),
    );
  }

}
