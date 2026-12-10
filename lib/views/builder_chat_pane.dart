/// CubicWeb Builder — Chat pane (transcript list + message
/// bubbles). Switcher/search live in builder_chat_switcher.dart.
part of 'agent_ide_view.dart';

extension _AgentIdeChatPane on _AgentIdeViewState {
  Widget _chatPane(BuildContext context, bool isDark) {
    return Obx(() {
      final planPending = c.pendingPlan.value != null;
      final hasDiffs = c.lastDiffs.isNotEmpty;
      final blockers =
          c.previewIssues.where((i) => i.blocksPreview).toList();
      final hasErrors =
          (c.consoleError.value?.isNotEmpty ?? false) || blockers.isNotEmpty;
      final searching = _chatSearchOn && _chatQuery.isNotEmpty;
      final busyNow =
          c.generating.value || c.fixing.value || c.stopping.value;
      // Terminal lines from the current AI run only — shown inline in
      // the conversation while/after the AI works, never pinned.
      final termLines = searching ? const <String>[] : _sessionTermLines();
      final hasTerm =
          termLines.isNotEmpty && (busyNow || _termCardVisible);
      // Inline position for the terminal card: directly under the
      // latest BUILD ACTIVITY entry (thinking → terminal → files in
      // one chronological block), not pinned at the very end. The
      // latest activity entry is also the "live" one while busy.
      var lastActivityIdx = -1;
      for (var i = c.transcript.length - 1; i >= 0; i--) {
        if (c.transcript[i]['role'] == 'activity') {
          lastActivityIdx = i;
          break;
        }
      }
      final termInsertIdx =
          lastActivityIdx >= 0 ? lastActivityIdx + 1 : c.transcript.length;
      final visible = <int>[];
      if (searching) {
        final q = _chatQuery.toLowerCase();
        for (var i = 0; i < c.transcript.length; i++) {
          final m = c.transcript[i];
          if (m['role'] == 'screenshot') continue;
          if (m['role'] == 'activity') {
            final steps = m['steps'];
            if (steps is List) {
              final hit = steps.any((s) {
                if (s is! Map) return false;
                return (s['text'] ?? '').toString().toLowerCase().contains(q) ||
                    (s['path'] ?? '').toString().toLowerCase().contains(q) ||
                    (s['detail'] ?? '').toString().toLowerCase().contains(q);
              });
              if (hit) visible.add(i);
            }
            continue;
          }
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
          const starters = [
            'Build a modern SaaS landing page with pricing & FAQ',
            'Create a clean developer portfolio with dark mode',
            'Design an analytics dashboard with charts & tables',
          ];
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  'No conversation yet.\nDescribe your website below to start from scratch — or pick a starter.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      height: 1.5,
                      color: Theme.of(context).hintColor),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final s in starters)
                      ActionChip(
                        label: Text(s,
                            style: GoogleFonts.plusJakartaSans(fontSize: 11.5)),
                        onPressed: () {
                          _askCtrl.text = s;
                          _askCtrl.selection =
                              TextSelection.collapsed(offset: s.length);
                          _askFocus.requestFocus();
                        },
                      ),
                  ],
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
        const projectStarters = [
          'Add dark mode toggle',
          'Make layout responsive',
          'Audit & fix console errors',
          'Polish animations & spacing',
        ];
        return Column(children: [
          _chatSwitcherBar(context, isDark),
          _chatSearchBar(context, isDark, searching, visible.length),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    'No conversation yet.\nAsk for changes below — every exchange lands here.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        height: 1.5,
                        color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final s in projectStarters)
                        ActionChip(
                          label: Text(s,
                              style: GoogleFonts.plusJakartaSans(fontSize: 11.5)),
                          onPressed: () {
                            _askCtrl.text = s;
                            _askCtrl.selection =
                                TextSelection.collapsed(offset: s.length);
                            _askFocus.requestFocus();
                          },
                        ),
                    ],
                  ),
                ]),
              ),
            ),
          ),
        ]);
      }
      return Column(children: [
        _chatSwitcherBar(context, isDark),
        _chatSearchBar(context, isDark, searching, visible.length),
        Expanded(
          child: Stack(children: [
          searching && visible.isEmpty
              ? Center(
                  child: Text('No messages match “$_chatQuery”',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Theme.of(context).hintColor)),
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    // Only THIS list (depth 0) counts — nested
                    // scrollers (code panes, terminal) must not
                    // toggle chat follow.
                    if (n.depth != 0) return false;
                    // User-gesture signal (Flutter source):
                    // UserScrollNotification.direction == forward
                    // means scrolling in the NEGATIVE offset
                    // direction = toward offset 0 = reading older
                    // history. reverse = toward the newest/bottom.
                    // Programmatic animateTo emits NO UserScroll-
                    // Notification, so jump/auto-scroll can never
                    // flip follow off or freeze mid-animation.
                    if (n is UserScrollNotification) {
                      // Metrics distance-to-bottom is the source of
                      // truth. Direction from the platform is
                      // unreliable here (observed inverted on
                      // device), so derive follow purely from
                      // distance: far = reading history (pause),
                      // near/at bottom = following (resume).
                      // Mid-jump, never touch follow.
                      if (!_chatJumping) {
                        final p0 = n.metrics;
                        _chatFollow =
                            p0.pixels >= p0.maxScrollExtent - 160;
                      }
                      return false;
                    }
                    if (n is ScrollUpdateNotification ||
                        n is ScrollMetricsNotification) {
                      final p = n.metrics;
                      final atBottom = p.maxScrollExtent <= 0 ||
                          p.pixels >= p.maxScrollExtent - 160;
                      if (atBottom != _chatAtBottom) {
                        _chatAtBottom = atBottom;
                        // Reaching bottom always re-engages follow,
                        // even mid-jump (the jump IS heading there).
                        if (atBottom) _chatFollow = true;
                      }
                      // Real drag moving AWAY from bottom (pixels
                      // decreasing) pauses follow immediately, so
                      // the pill appears during the gesture instead
                      // of only after release. Programmatic scrolls
                      // have dragDetails == null and never pause.
                      if (n is ScrollUpdateNotification &&
                          n.dragDetails != null &&
                          n.scrollDelta != null &&
                          n.scrollDelta! < 0 &&
                          p.pixels < p.maxScrollExtent - 160 &&
                          !_chatJumping) {
                        _chatFollow = false;
                      }
                    }
                    return false;
                  },
                  child: ListView.builder(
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
            return planCard(
              context,
              isDark,
              onRevise: () {
                const seed = 'Revise the plan: ';
                _askCtrl.text = seed;
                _askCtrl.selection =
                    const TextSelection.collapsed(offset: seed.length);
                _askFocus.requestFocus();
              },
            );
          }
          if (!searching && hasTerm && idx == termInsertIdx) {
            return _terminalSessionCard(context, isDark, termLines,
                live: busyNow);
          }
          final tIdx = searching
              ? visible[i]
              : (hasTerm && idx > termInsertIdx ? idx - 1 : idx);
          final m = c.transcript[tIdx];
          final role = m['role'];
          if (role == 'screenshot') {
            return _screenshotBubble(context, isDark, m);
          }
          if (role == 'activity') {
            List<Map<String, String>>? steps;
            if (m['steps'] is List) {
              steps = (m['steps'] as List).map((s) {
                if (s is Map) {
                  return s.map((k, v) => MapEntry(k.toString(), v.toString()));
                }
                return <String, String>{};
              }).toList();
            }
            final liveAct = busyNow && tIdx == lastActivityIdx;
            return activityCard(context, isDark,
                key: ValueKey('act-$tIdx'),
                steps: steps,
                liveOverride: liveAct,
                onOpenFile: (p) => _openFileTab(p));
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
                    onTapLink: (_, href, __) {
                      if (href != null &&
                          (href.startsWith('http://') ||
                              href.startsWith('https://'))) {
                        Get.to(() => BrowserView(initialUrl: href));
                      }
                    },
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
                          color: user ? Colors.white : null,
                          backgroundColor: user
                              ? Colors.white.withValues(alpha: 0.18)
                              : (isDark
                                  ? Colors.black26
                                  : Colors.black.withValues(alpha: 0.05))),
                      codeblockDecoration: BoxDecoration(
                        color: isDark ? Colors.black38 : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                      ),
                    ),
                  ),
                  if (user) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (_msgTimeLabel(m).isNotEmpty) ...[
                          Text(
                            _msgTimeLabel(m),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 10, color: Colors.white60),
                          ),
                          const Spacer(),
                        ],
                        TextButton.icon(
                          style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: Colors.white70),
                          icon: const Icon(LucideIcons.gitBranch, size: 13),
                          label: const Text('Branch'),
                          onPressed: busyNow
                              ? null
                              : () => _confirmRewindTurn(
                                  context, tIdx, m,
                                  retryAfter: false),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: Colors.white70),
                          icon: const Icon(LucideIcons.refreshCw, size: 13),
                          label: const Text('Retry'),
                          onPressed: busyNow
                              ? null
                              : () => _confirmRewindTurn(
                                  context, tIdx, m,
                                  retryAfter: true),
                        ),
                      ],
                    ),
                  ],
                  if (!user) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _actionButton(
                          context,
                          isDark,
                          LucideIcons.copy,
                          'Copy',
                          () {
                            Clipboard.setData(
                                ClipboardData(text: (m['text'] ?? '').toString()));
                            AppSnackbar.showTop('Copied',
                                'Message copied to clipboard',
                                logHistory: false);
                          },
                        ),
                        if (m['has_build'] == true) ...[
                          const SizedBox(width: 8),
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
                        const Spacer(),
                        if ((m['model'] ?? '').toString().isNotEmpty ||
                            _msgTimeLabel(m).isNotEmpty)
                          Flexible(
                            child: Text(
                              [
                                if ((m['model'] ?? '').toString().isNotEmpty)
                                  (m['model'] ?? '').toString(),
                                if (_msgTimeLabel(m).isNotEmpty)
                                  _msgTimeLabel(m),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  color: Theme.of(context).hintColor),
                            ),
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
          // Jump-to-latest pill: appears when the user scrolled up
          // (auto-follow paused) so new steps never yank the view.
          Obx(() {
            if (searching || _chatAtBottomRx.value) {
              return const SizedBox.shrink();
            }
            return Positioned(
              right: 14,
              bottom: 10,
              child: Material(
                color: Dt.accent,
                borderRadius: BorderRadius.circular(999),
                elevation: 4,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _jumpToLatest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.arrowDownToLine,
                              size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Jump to latest',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ]),
                  ),
                ),
              ),
            );
          }),
          ]),
        ),
      ]);
    });
  }

  String _msgTimeLabel(Map<String, dynamic> m) {
    final ts = m['ts'];
    if (ts is! int || ts <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _confirmRewindTurn(
    BuildContext context,
    int tIdx,
    Map<String, dynamic> m, {
    required bool retryAfter,
  }) async {
    final cp = (m['cp'] ?? '').toString();
    final hasTrailing = tIdx < c.transcript.length - 1;
    var restoreFiles = cp.isNotEmpty;
    if (hasTrailing || cp.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dctx) => StatefulBuilder(
          builder: (dctx, setDlg) => AlertDialog(
            title: Text(retryAfter ? 'Retry from this prompt?' : 'Branch from this prompt?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasTrailing)
                  Text(
                    'Messages after this turn will be removed from the current chat.',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                  ),
                if (cp.isNotEmpty) ...[
                  if (hasTrailing) const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: restoreFiles,
                    onChanged: (v) => setDlg(() => restoreFiles = v ?? false),
                    title: Text(
                      'Also restore project files to before this prompt',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                onPressed: () => Navigator.pop(dctx, true),
                child: Text(retryAfter ? 'Retry' : 'Branch'),
              ),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
    }

    final text = (m['text'] ?? '').toString();
    if (restoreFiles && cp.isNotEmpty) {
      await c.rollbackToTurnCheckpoint(cp);
    }
    c.truncateTranscriptFrom(tIdx);
    if (_chatSearchOn) {
      _chatSearchOn = false;
      _chatQuery = '';
      _chatSearchCtrl.clear();
    }
    if (retryAfter) {
      _askCtrl.text = text;
      _sendFromAskBar();
    } else {
      _askCtrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _askFocus.requestFocus();
      _refresh(() {});
    }
  }

  /// Find-in-chat: the search icon itself expands into a medium search
  /// box in the same spot (no second row below). ✕ collapses it back.
}
