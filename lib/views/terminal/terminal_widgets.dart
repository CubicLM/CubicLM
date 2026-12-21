part of 'terminal_view.dart';

extension _TerminalWidgets on _TerminalViewState {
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
