/// CubicWeb Builder — Chat pane (transcript list, message
/// bubbles, find-in-chat).
part of 'agent_ide_view.dart';

extension _AgentIdeChatPane on _AgentIdeViewState {
  /// Multiple chats per project: switcher row (active chat title +
  /// New chat). Tapping opens the switcher sheet.
  Widget _chatSwitcherBar(BuildContext context, bool isDark) {
    return Obx(() {
      final p = c.project.value;
      if (p == null) return const SizedBox.shrink();
      final activeId = c.activeChatId.value;
      AgentChat? active;
      for (final ch in c.projectChats) {
        if (ch.id == activeId) {
          active = ch;
          break;
        }
      }
      final title = active?.title ??
          AgentChat.autoTitle(
              (c.transcript.firstWhereOrNull(
                          (m) => m['role'] == 'user')?['text'] ??
                      '')
                  .toString());
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _showChatSwitcher(context, isDark),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(children: [
                  Icon(LucideIcons.messagesSquare,
                      size: 14, color: Theme.of(context).hintColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(title.isEmpty ? 'Chat' : title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).hintColor)),
                  ),
                  Text(
                    '${c.projectChats.length} chat${c.projectChats.length == 1 ? '' : 's'}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10, color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(width: 4),
                  Icon(LucideIcons.chevronDown,
                      size: 14, color: Theme.of(context).hintColor),
                ]),
              ),
            ),
          ),
          IconButton(
            tooltip: 'New chat',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.messageSquarePlus, size: 17),
            onPressed:
                (c.generating.value || c.fixing.value) ? null : () async {
              await c.newChat();
              _refresh(() {});
            },
          ),
        ]),
      );
    });
  }

  void _showChatSwitcher(BuildContext context, bool isDark) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Obx(() {
          final chats = c.projectChats.toList();
          final activeId = c.activeChatId.value;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Chats in this project',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (chats.isEmpty)
                  Text('No saved chats yet — your first prompt creates one.',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: Theme.of(sheetCtx).hintColor)),
                for (final ch in chats)
                  ListTile(
                    dense: true,
                    leading: Icon(
                        ch.id == activeId
                            ? LucideIcons.checkCircle2
                            : LucideIcons.messageSquare,
                        size: 16,
                        color: ch.id == activeId
                            ? Dt.accent
                            : Theme.of(sheetCtx).hintColor),
                    title: Text(ch.title.isEmpty ? 'Chat' : ch.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${ch.events.length} messages · ${DateTime.fromMillisecondsSinceEpoch(ch.updatedMs).toString().substring(0, 16)}',
                        style: const TextStyle(fontSize: 11)),
                    trailing: ch.id == activeId
                        ? null
                        : IconButton(
                            tooltip: 'Delete chat',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(LucideIcons.trash2, size: 15),
                            onPressed: () async {
                              await c.deleteChat(ch.id);
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            },
                          ),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await c.switchChat(ch.id);
                      _refresh(() {});
                    },
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Dt.accent),
                    onPressed: () async {
                      Navigator.pop(sheetCtx);
                      await c.newChat();
                      _refresh(() {});
                    },
                    icon: const Icon(LucideIcons.messageSquarePlus, size: 15),
                    label: const Text('New chat'),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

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
        _chatSwitcherBar(context, isDark),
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
                steps: steps,
                liveOverride: liveAct,
                onOpenFile: (p) {
                  _openFileTab(p);
                  _refresh(() => _tab = 'files');
                });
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
}
