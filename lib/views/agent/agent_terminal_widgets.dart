part of 'agent_terminal_pane.dart';

extension _AgentTerminalWidgets on _AgentTerminalPaneState {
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
        action: () => _applyState(() {
          _ctrlArmed = !_ctrlArmed;
          if (_ctrlArmed) _altArmed = false;
        })
      ),
      (
        label: 'ALT',
        seq: null,
        action: () => _applyState(() {
          _altArmed = !_altArmed;
          if (_altArmed) _ctrlArmed = false;
        })
      ),
      (
        label: 'SHIFT',
        seq: null,
        action: () => _applyState(() {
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
