/// Chat pane, actions, templates, terminal colors.
///
/// Split from `agent_ide_view.dart` - behavior is unchanged.
/// Contains: _chatPane(), _actionButton(), _splitOrPreview(), _templateGrid(), _termColor()
part of 'agent_ide_view.dart';

extension _AgentIdeChat on _AgentIdeViewState {
  Widget _chatPane(BuildContext context, bool isDark) {
    return Obx(() {
      final planPending = c.pendingPlan.value != null;
      final hasDiffs = c.lastDiffs.isNotEmpty;
      final blockers =
          c.previewIssues.where((i) => i.blocksPreview).toList();
      final hasErrors =
          (c.consoleError.value?.isNotEmpty ?? false) || blockers.isNotEmpty;
      final searching = _chatSearchOn && _chatQuery.isNotEmpty;
      final busyNow = c.generating.value || c.fixing.value;
      // Terminal lines from the current AI run only — shown inline in
      // the conversation while/after the AI works, never pinned.
      final termLines = searching ? const <String>[] : _sessionTermLines();
      final hasTerm =
          termLines.isNotEmpty && (busyNow || _termCardVisible);
      final visible = <int>[];
      if (searching) {
        final q = _chatQuery.toLowerCase();
        for (var i = 0; i < c.transcript.length; i++) {
          final m = c.transcript[i];
          if (m['role'] == 'activity' || m['role'] == 'screenshot') continue;
          if (((m['text'] ?? '') as String).toLowerCase().contains(q)) {
            visible.add(i);
          }
        }
      }
      final itemCount = searching
          ? visible.length
          : c.transcript.length +
              (hasTerm ? 1 : 0) +
              (planPending ? 1 : 0) +
              (hasDiffs ? 1 : 0) +
              (hasErrors ? 1 : 0);

      if (itemCount == 0 && !searching) {
        final hasProject = c.project.value != null;
        if (!hasProject) {
          // Home content (templates/recents/scratch) lives on the Home
          // tab — Chat just explains how to start.
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  'No conversation yet.\nDescribe your website below to start from scratch — or pick a template from Home.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      height: 1.5,
                      color: Theme.of(context).hintColor),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _refresh(() => _tab = 'home'),
                  icon: const Icon(LucideIcons.home, size: 15),
                  label: const Text('Go to Home'),
                ),
              ]),
            ),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No conversation yet.\nDescribe the project above or ask for changes below — every exchange lands here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  height: 1.5,
                  color: Theme.of(context).hintColor),
            ),
          ),
        );
      }
      return Column(children: [
        _chatSearchBar(context, isDark, searching, visible.length),
        Expanded(
          child: searching && visible.isEmpty
              ? Center(
                  child: Text('No messages match “$_chatQuery”',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Theme.of(context).hintColor)),
                )
              : ListView.builder(
        controller: _chatScroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        itemCount: itemCount,
        itemBuilder: (_, i) {
          var idx = i;
          final termOff = hasTerm ? 1 : 0;
          if (!searching &&
              hasErrors &&
              idx ==
                  c.transcript.length +
                      termOff +
                      (planPending ? 1 : 0) +
                      (hasDiffs ? 1 : 0)) {
            return _errorCard(context, isDark, blockers);
          }
          if (!searching &&
              hasDiffs &&
              idx == c.transcript.length + termOff + (planPending ? 1 : 0)) {
            return diffCard(context, isDark);
          }
          if (!searching &&
              planPending &&
              idx == c.transcript.length + termOff) {
            return planCard(context, isDark);
          }
          if (!searching && hasTerm && idx == c.transcript.length) {
            return _terminalSessionCard(context, isDark, termLines,
                live: busyNow);
          }
          final tIdx = searching ? visible[i] : idx;
          final m = c.transcript[tIdx];
          final role = m['role'];
          if (role == 'screenshot') {
            return _screenshotBubble(context, isDark, m);
          }
          if (role == 'activity') {
            final steps = m['steps'] as List<Map<String, String>>?;
            return activityCard(context, isDark, steps: steps);
          }
          final user = role == 'user';
          return Align(
            alignment: user ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.85),
              decoration: BoxDecoration(
                color: user
                    ? Dt.accent
                    : (isDark ? AppColors.surface : const Color(0xFFFFFFFF)),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(user ? 16 : 4),
                  bottomRight: Radius.circular(user ? 4 : 16),
                ),
                border: !user && !isDark 
                    ? Border.all(color: Dt.hairline) 
                    : null,
                boxShadow: !user ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ] : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkdownBody(
                    data: m['text'] ?? '',
                    selectable: true,
                    extensionSet: md.ExtensionSet(
                      [const ComponentSyntax(), const ArchitectureSyntax(), ...md.ExtensionSet.gitHubFlavored.blockSyntaxes],
                      [...md.ExtensionSet.gitHubFlavored.inlineSyntaxes],
                    ),
                    builders: {
                      'component': ComponentElementBuilder(isDark: isDark),
                      'architecture': ArchitectureElementBuilder(
                        isDark: isDark,
                        onNodeClick: (name) => _openFileTab(name),
                      ),
                      'pre': _CodeBlockBuilder(
                        isDark: isDark,
                        onCopy: (code) => _copyCode(code),
                        onInsert: (code) =>
                            _insertCodeSheet(context, isDark, code),
                        onRun: (code) => _runCode(code),
                      ),
                    },
                    styleSheet: MarkdownStyleSheet(
                      p: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          height: 1.5,
                          color: user
                              ? Colors.white
                              : (isDark ? AppColors.textPrimary : Dt.textPrimary)),
                      code: GoogleFonts.firaCode(
                          fontSize: 12,
                          backgroundColor: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.05)),
                      codeblockDecoration: BoxDecoration(
                        color: isDark ? Colors.black38 : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                      ),
                    ),
                  ),
                  if (user) ...[
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: Colors.white70),
                        icon: const Icon(LucideIcons.gitBranch, size: 13),
                        label: const Text('Branch'),
                        onPressed: () {
                          final text = (m['text'] ?? '').toString();
                          if (tIdx + 1 < c.transcript.length) {
                            c.transcript.removeRange(
                                tIdx + 1, c.transcript.length);
                          }
                          _askCtrl.text = text;
                          _askFocus.requestFocus();
                          _refresh(() {});
                        },
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: Colors.white70),
                        icon: const Icon(LucideIcons.refreshCw, size: 13),
                        label: const Text('Retry'),
                        onPressed: (c.generating.value || c.fixing.value)
                            ? null
                            : () {
                                final text = (m['text'] ?? '').toString();
                                c.transcript
                                    .removeRange(tIdx, c.transcript.length);
                                _askCtrl.text = text;
                                _sendFromAskBar();
                              },
                      ),
                    ]),
                  ],
                  if (!user && m['has_build'] == true) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _actionButton(
                          context,
                          isDark,
                          LucideIcons.eye,
                          'Preview',
                          () => _refresh(() => _tab = 'preview'),
                        ),
                        const SizedBox(width: 8),
                        _actionButton(
                          context,
                          isDark,
                          LucideIcons.fileCode,
                          'Code',
                          () => _refresh(() => _tab = 'files'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
              ),
        ),
      ]);
    });
  }

  /// Find-in-chat: the search icon itself expands into a medium search
  /// box in the same spot (no second row below). ✕ collapses it back.
  Widget _chatSearchBar(
      BuildContext context, bool isDark, bool searching, int matches) {
    if (!_chatSearchOn) {
      return Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          tooltip: 'Find in chat',
          icon: Icon(LucideIcons.search,
              size: 17, color: Theme.of(context).hintColor),
          onPressed: () => _refresh(() => _chatSearchOn = true),
        ),
      );
    }
    final fieldWidth = MediaQuery.of(context).size.width * 0.62;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (searching)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('$matches match${matches == 1 ? '' : 'es'}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ),
        SizedBox(
          width: fieldWidth,
          height: 38,
          child: TextField(
            controller: _chatSearchCtrl,
            autofocus: true,
            style: GoogleFonts.plusJakartaSans(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search conversation…',
              hintStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: Theme.of(context).hintColor),
              prefixIcon: const Icon(LucideIcons.search, size: 15),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 34, minHeight: 38),
              isDense: true,
              filled: true,
              fillColor: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(19),
                borderSide: BorderSide(
                    color: isDark ? Colors.white12 : Colors.black12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(19),
                borderSide: BorderSide(
                    color: isDark ? Colors.white12 : Colors.black12),
              ),
            ),
            onChanged: (v) => _refresh(() => _chatQuery = v),
          ),
        ),
        IconButton(
          tooltip: 'Close search',
          icon: Icon(LucideIcons.x,
              size: 16, color: Theme.of(context).hintColor),
          onPressed: () => _refresh(() {
            _chatSearchOn = false;
            _chatQuery = '';
            _chatSearchCtrl.clear();
          }),
        ),
      ]),
    );
  }
  /// Watches generating/fixing edges: anchors the terminal at run start
  /// and keeps the finished run's card visible in the conversation.
  void _termWatch() {
    final busyNow = c.generating.value || c.fixing.value;
    if (busyNow && !_termWasBusy) {
      _termAnchor = c.terminal.length;
      _termCardVisible = false;
      _termExpandedOverride = null;
    } else if (!busyNow && _termWasBusy) {
      if (c.terminal.length > _termAnchor) _termCardVisible = true;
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
                      color: Colors.white70)),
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

  /// Interactive error card: console/validation errors as a tappable chat
  /// item — open the offending file or fix with AI in one tap.
  Widget _errorCard(
      BuildContext context, bool isDark, List<dynamic> blockers) {
    final issue = blockers.isNotEmpty ? blockers.first : null;
    final message = (c.consoleError.value?.isNotEmpty ?? false)
        ? c.consoleError.value!
        : (issue?.message ?? 'Preview error');
    final good = c.generating.value || c.fixing.value;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(LucideIcons.alertTriangle,
                size: 16, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Preview error',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.error)),
            ),
            if (blockers.length > 1)
              Text('+${blockers.length - 1} more',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: Theme.of(context).hintColor)),
          ]),
          const SizedBox(height: 6),
          Text(message,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  height: 1.4,
                  color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
          if (issue?.path != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(issue!.path!,
                  style: GoogleFonts.firaCode(
                      fontSize: 11, color: Theme.of(context).hintColor)),
            ),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  visualDensity: VisualDensity.compact),
              icon: const Icon(LucideIcons.wrench, size: 13),
              label: Text(good ? 'Fixing…' : 'Fix with AI'),
              onPressed: good ? null : () => c.repairFromError(),
            ),
            if (issue?.path != null) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                icon: const Icon(LucideIcons.fileCode, size: 13),
                label: const Text('Open file'),
                onPressed: () => _openFileTab(issue!.path!),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    AppSnackbar.showTop('Copied', 'Code block copied to clipboard.',
        logHistory: false);
  }

  /// Runs a shell-ish code block in the builder terminal.
  void _runCode(String code) {
    final lines = code
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    if (lines.isEmpty) return;
    for (final line in lines) {
      c.sendStdin(line);
    }
    _refresh(() => _tab = 'console');
    AppSnackbar.showTop('Sent to terminal', '${lines.length} line(s) running.',
        logHistory: false);
  }

  /// "Insert to file": pick an existing project file or name a new one,
  /// then write the code block there and open it.
  Future<void> _insertCodeSheet(
      BuildContext context, bool isDark, String code) async {
    if (c.project.value == null) {
      AppSnackbar.showTop('No project open', 'Build or open a project first.',
          type: 'error');
      return;
    }
    final files = c.files.toList()..sort();
    final target = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Insert code into…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final f in files)
                    ListTile(
                      dense: true,
                      leading: const Icon(LucideIcons.fileCode, size: 16),
                      title: Text(f,
                          style: GoogleFonts.firaCode(fontSize: 12)),
                      onTap: () => Navigator.pop(ctx, f),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(LucideIcons.filePlus, size: 16),
              title: const Text('New file…'),
              onTap: () async {
                final ctrl = TextEditingController(text: 'snippet.js');
                final name = await showDialog<String>(
                  context: ctx,
                  builder: (dctx) => AlertDialog(
                    title: const Text('New file name'),
                    content: TextField(
                      controller: ctrl,
                      autofocus: true,
                      decoration: const InputDecoration(isDense: true),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () =>
                              Navigator.pop(dctx, ctrl.text.trim()),
                          child: const Text('Create')),
                    ],
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx, name);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (target == null || target.trim().isEmpty) return;
    final ok = await c.insertIntoFile(target, code);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.showTop('Inserted', '$target updated.', logHistory: false);
      _openFileTab(target);
      _refresh(() => _tab = 'files');
    } else {
      AppSnackbar.showTop('Insert failed', 'Could not write $target.',
          type: 'error');
    }
  }

  /// Exports the whole conversation as Markdown or standalone HTML.
  Future<void> _exportConversation(String format) async {
    final mdText = transcriptToMarkdown(c.transcript.toList());
    try {
      if (format == 'html') {
        final htmlBody = md.markdownToHtml(mdText);
        final html = '<!DOCTYPE html>\n<html><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>CubicWeb Builder chat</title>'
            '<style>body{font-family:system-ui,sans-serif;max-width:820px;margin:24px auto;padding:0 16px;line-height:1.55}pre{background:#111827;color:#e5e7eb;padding:12px;border-radius:8px;overflow-x:auto}code{font-family:ui-monospace,monospace}</style>'
            '</head><body>$htmlBody</body></html>';
        await ExportFile.quickExport(
          text: html,
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.html',
          mimeType: 'text/html',
        );
      } else if (format == 'pdf') {
        final bytes = await PromptExport.buildPdfBytes(mdText);
        await ExportFile.quickExport(
          bytes: bytes,
          shareText: mdText,
          shareSubject: 'CubicWeb Builder conversation',
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.pdf',
          mimeType: 'application/pdf',
        );
      } else {
        await ExportFile.quickExport(
          text: mdText,
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.md',
          mimeType: 'text/markdown',
        );
      }
      AppSnackbar.showTop('Chat exported', 'Saved to your exports.', logHistory: false);
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e', type: 'error');
    }
  }

  Widget _actionButton(BuildContext context, bool isDark, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.1) : Dt.hairline,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: Dt.accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.textPrimary : Dt.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _splitOrPreview(BuildContext context, bool isDark) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    if (!isLandscape) {
      return _previewPane(context, isDark, c.revision.value);
    }
    return Row(children: [
      Expanded(
        flex: 3,
        child: _previewPane(context, isDark, c.revision.value),
      ),
      Container(
        width: 1,
        color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
      ),
      Expanded(
        flex: 2,
        child: _filesPane(context, isDark),
      ),
    ]);
  }

  Color _termColor(String line) {
    if (line.contains('✗')) return const Color(0xFFF48771);
    if (line.contains('✓')) return const Color(0xFFA6E3A1);
    if (line.contains('⚙')) return const Color(0xFFCBA6F7);
    if (line.contains('■')) return const Color(0xFFFAB387);
    if (line.startsWith('[') && line.contains('> ')) {
      return const Color(0xFF89DCEB);
    }
    return const Color(0xFFCDD6F4);
  }
}

/// Code-block renderer with inline actions: Copy / Insert to file / Run
/// (Run only for shell-ish languages, where pasting into the terminal
/// actually makes sense).
class _CodeBlockBuilder extends MarkdownElementBuilder {
  final bool isDark;
  final void Function(String code) onCopy;
  final void Function(String code) onInsert;
  final void Function(String code) onRun;
  _CodeBlockBuilder({
    required this.isDark,
    required this.onCopy,
    required this.onInsert,
    required this.onRun,
  });

  @override
  Widget visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final code = element.textContent.trim();
    String? lang;
    for (final child in element.children ?? const <md.Node>[]) {
      if (child is md.Element) {
        final cls = child.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          lang = cls.substring('language-'.length);
        }
        break;
      }
    }
    const runnableLangs = {'shell', 'bash', 'sh', 'zsh', 'terminal', 'console'};
    final runnable = lang == null || runnableLangs.contains(lang);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.38)
            : const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(lang?.isNotEmpty == true ? lang! : 'code',
                  style: GoogleFonts.firaCode(
                      fontSize: 10, color: Colors.white54)),
            ),
            const Spacer(),
            _btn(LucideIcons.copy, 'Copy', () => onCopy(code)),
            _btn(LucideIcons.filePlus, 'Insert to file', () => onInsert(code)),
            if (runnable)
              _btn(LucideIcons.terminal, 'Run', () => onRun(code)),
          ]),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: Text(code,
                  style: GoogleFonts.firaCode(
                      fontSize: 12,
                      height: 1.45,
                      color: const Color(0xFFE2E8F0))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, String label, VoidCallback onTap) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      icon: Icon(icon, size: 13),
      label: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11, color: Colors.white70)),
      onPressed: onTap,
    );
  }
}

/// Animated thinking dots for the live progress pill — pulses while the
/// model plans/streams so the wait reads as alive, not frozen.
class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl.view,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Opacity(
                opacity: _pulse(i),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Dt.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  double _pulse(int i) {
    // Triangular wave travelling across the three dots.
    final phase = (_ctrl.value * 3 - i) % 3;
    final tri = phase < 1.5 ? phase / 1.5 : (3 - phase) / 1.5;
    return 0.25 + 0.75 * tri.clamp(0.0, 1.0);
  }
}
