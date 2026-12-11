/// CubicWeb Builder — Chat activity (prompt queue, in-chat
/// terminal session card, screenshot bubbles).
part of 'agent_ide_view.dart';

extension _AgentIdeChatActivity on _AgentIdeViewState {
  /// Watches generating/fixing edges: anchors the terminal at run start
  /// and keeps the finished run's card visible in the conversation.
  /// Sends the next queued message when the builder goes idle.
  void _drainPromptQueue() {
    if (!mounted || c.promptQueue.isEmpty) return;
    if (c.generating.value ||
        c.fixing.value ||
        c.stopping.value ||
        c.paused.value ||
        c.verifyRunning) {
      return;
    }
    final next = c.dequeuePrompt();
    if (next == null) return;
    c.topic.value = next.text;
    if (next.imageBase64 != null) {
      c.attachedImage.value = next.imageBase64;
    }
    if (c.project.value != null) {
      c.modifyProject();
    } else {
      c.newProject();
    }
  }

  /// Queued-message chips above the composer (sent while AI was busy).
  Widget _promptQueueBar(BuildContext context, bool isDark) {
    return Obx(() {
      if (c.promptQueue.isEmpty) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: Row(children: [
          Icon(LucideIcons.clock,
              size: 13, color: Theme.of(context).hintColor),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < c.promptQueue.length; i++)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: isDark ? Colors.white10 : Dt.hairline),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (i < c.promptQueueImages.length &&
                          c.promptQueueImages[i] != null) ...[
                        const Icon(LucideIcons.image,
                            size: 11, color: Dt.accent),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        c.promptQueue[i].length > 34
                            ? '${c.promptQueue[i].substring(0, 34)}…'
                            : c.promptQueue[i],
                        style: GoogleFonts.plusJakartaSans(fontSize: 11.5),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => c.removeQueuedPrompt(i),
                        child: Icon(LucideIcons.x,
                            size: 12, color: Theme.of(context).hintColor),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      );
    });
  }

  void _termWatch() {
    final busyNow =
        c.generating.value || c.fixing.value || c.stopping.value;
    if (busyNow && !_termWasBusy) {
      _termAnchor = c.terminal.length;
      _termCardVisible = false;
      _termExpandedOverride = null;
      // Fresh run: live-write card starts expanded, no file pane open.
      _liveCardCollapsed = null;
      _liveCardOpenPath = null;
      _liveFileHeights.clear();
    } else if (!busyNow && _termWasBusy) {
      if (c.terminal.length > _termAnchor) _termCardVisible = true;
      // Drain queued user messages (sent while busy) — after Browser
      // Automation verification gets its chance (its guard checks
      // generating, and verifyRunning defers the drain).
      _drainPromptQueue();
      // Browser Automation: after a build finishes, switch to Preview
      // (the WebView only exists there), then screenshot + visual review.
      if (c.browserAutomation.value) {
        _refresh(() => _tab = 'preview');
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) unawaited(c.verifyPreviewWithAi());
        });
      }
    }
    _termWasBusy = busyNow;
  }

  /// Terminal lines emitted since the current/last AI run started.
  /// Only real terminal work belongs here: command echoes, stdout/stderr
  /// and errors. Chat-text echoes and pure build-status lines (✓/■/⚙ —
  /// already shown in BUILD ACTIVITY) are filtered out.
  List<String> _sessionTermLines() {
    final all = c.terminal;
    if (_termAnchor >= all.length) return const <String>[];
    bool keep(String line) {
      final i = line.indexOf('] ');
      final payload = i >= 0 ? line.substring(i + 2) : line;
      if (payload.startsWith('> modify:') ||
          payload.startsWith('> plan:') ||
          payload.startsWith('> build from plan') ||
          payload.startsWith('> auto-test:') ||
          payload.startsWith('> generate asset:') ||
          payload.startsWith('> auto-polish:')) {
        return false;
      }
      if (payload.startsWith('✓') ||
          payload.startsWith('■') ||
          payload.startsWith('⚙')) {
        return false;
      }
      return true;
    }

    return all.sublist(_termAnchor).where(keep).toList();
  }

  /// Inline conversation card for one AI run's terminal activity —
  /// expanded live while the AI works, collapsed summary afterwards.
  /// Only rendered when the run actually wrote to the terminal.
  Widget _terminalSessionCard(BuildContext context, bool isDark,
      List<String> lines,
      {required bool live}) {
    final shown = lines.length > 40 ? lines.sublist(lines.length - 40) : lines;
    final open = _termExpandedOverride ?? live;
    final last = lines.isEmpty ? '' : lines.last;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF14161D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _refresh(
              () => _termExpandedOverride = !( _termExpandedOverride ?? live)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              Icon(live ? LucideIcons.refreshCw : LucideIcons.terminal,
                  size: 14, color: live ? Dt.accent : Colors.white60),
              const SizedBox(width: 8),
              Text(live ? 'Terminal · running…' : 'Terminal',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 10.5, color: Colors.white54)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: Dt.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: () => _refresh(() => _tab = 'console'),
                child: Text('Console',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Dt.accent)),
              ),
              if (!live)
                IconButton(
                  tooltip: 'Dismiss',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(LucideIcons.x,
                      size: 14, color: Colors.white54),
                  onPressed: () => _refresh(() {
                    _termCardVisible = false;
                    _termAnchor = c.terminal.length;
                  }),
                ),
              Icon(open ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                  size: 15, color: Colors.white54),
            ]),
          ),
        ),
        if (open) ...[
          const Divider(height: 1, color: Colors.white10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 150),
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              itemCount: shown.length,
              itemBuilder: (_, i) => Text(shown[i],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5,
                      height: 1.45,
                      color: _termColor(shown[i]))),
            ),
          ),
        ],
      ]),
    );
  }

  /// Browser Automation screenshot bubble: tap for fullscreen.
  Widget _screenshotBubble(
      BuildContext context, bool isDark, Map<String, dynamic> m) {
    final b64 = (m['text'] ?? '').toString();
    if (b64.isEmpty) return const SizedBox.shrink();
    Uint8List? bytes;
    try {
      bytes = base64Decode(b64);
    } catch (_) {}
    if (bytes == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Dt.hairline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  backgroundColor: Colors.transparent,
                  insetPadding: const EdgeInsets.all(16),
                  child: InteractiveViewer(
                    child: Image.memory(bytes!, fit: BoxFit.contain),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                    child: Row(children: [
                      const Icon(LucideIcons.camera,
                          size: 13, color: Dt.accent),
                      const SizedBox(width: 6),
                      Text('Preview screenshot · Browser Automation',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).hintColor)),
                    ]),
                  ),
                  Image.memory(bytes,
                      height: 170, width: double.infinity, fit: BoxFit.cover),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

}
