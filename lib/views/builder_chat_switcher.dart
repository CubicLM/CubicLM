/// CubicWeb Builder — chat switcher + find-in-chat (multiple
/// chats per project, search bar).
part of 'agent_ide_view.dart';

extension _AgentIdeChatSwitcher on _AgentIdeViewState {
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
            tooltip: _chatSearchOn ? 'Close search' : 'Find in chat',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _chatSearchOn ? LucideIcons.searchX : LucideIcons.search,
              size: 16,
              color: _chatSearchOn
                  ? Dt.accent
                  : Theme.of(context).hintColor,
            ),
            onPressed: () => _refresh(() {
              _chatSearchOn = !_chatSearchOn;
              if (!_chatSearchOn) {
                _chatQuery = '';
                _chatSearchCtrl.clear();
              }
            }),
          ),
          IconButton(
            tooltip: 'New chat',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.messageSquarePlus, size: 17),
            onPressed:
                (c.generating.value || c.fixing.value || c.stopping.value)
                    ? null
                    : () async {
                        _chatFollow = true;
                        _chatAtBottom = true;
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
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: Obx(() {
          final chats = c.projectChats.toList();
          final activeId = c.activeChatId.value;
          final maxH = MediaQuery.sizeOf(sheetCtx).height * 0.65;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Padding(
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
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                          'No saved chats yet — your first prompt creates one.',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: Theme.of(sheetCtx).hintColor)),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: chats.length,
                        itemBuilder: (_, i) {
                          final ch = chats[i];
                          final isActive = ch.id == activeId;
                          return ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: Icon(
                                isActive
                                    ? LucideIcons.checkCircle2
                                    : LucideIcons.messageSquare,
                                size: 16,
                                color: isActive
                                    ? Dt.accent
                                    : Theme.of(sheetCtx).hintColor),
                            title: Text(
                                ch.title.isEmpty ? 'Chat' : ch.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '${ch.events.length} messages · ${DateTime.fromMillisecondsSinceEpoch(ch.updatedMs).toString().substring(0, 16)}',
                                style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Rename chat',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(LucideIcons.pencil,
                                      size: 14),
                                  onPressed: () => _promptRenameChat(
                                      sheetCtx, ch),
                                ),
                                if (!isActive)
                                  IconButton(
                                    tooltip: 'Delete chat',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(LucideIcons.trash2,
                                        size: 15),
                                    onPressed: () => _confirmDeleteChat(
                                        sheetCtx, ch),
                                  ),
                              ],
                            ),
                            onTap: () async {
                              Navigator.pop(sheetCtx);
                              _chatFollow = true;
                              _chatAtBottom = true;
                              await c.switchChat(ch.id);
                              _refresh(() {});
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: Dt.accent),
                      onPressed: () async {
                        Navigator.pop(sheetCtx);
                        _chatFollow = true;
                        _chatAtBottom = true;
                        await c.newChat();
                        _refresh(() {});
                      },
                      icon: const Icon(LucideIcons.messageSquarePlus,
                          size: 15),
                      label: const Text('New chat'),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _promptRenameChat(BuildContext ctx, AgentChat ch) async {
    final ctrl = TextEditingController(text: ch.title);
    try {
      final next = await showDialog<String>(
        context: ctx,
        builder: (dctx) => AlertDialog(
          title: const Text('Rename chat'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Chat title',
              isDense: true,
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(dctx, ctrl.text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (next != null && next.isNotEmpty) {
        await c.renameChat(ch.id, next);
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _confirmDeleteChat(BuildContext ctx, AgentChat ch) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: const Text('Delete chat?'),
        content: Text(
          'Remove "${ch.title.isEmpty ? 'Chat' : ch.title}"? Project files will not be affected.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await c.deleteChat(ch.id);
    }
  }
  Widget _chatSearchBar(
      BuildContext context, bool isDark, bool searching, int matches) {
    if (!_chatSearchOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Row(children: [
        Expanded(
          child: SizedBox(
            height: 36,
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
                    const BoxConstraints(minWidth: 34, minHeight: 36),
                isDense: true,
                filled: true,
                fillColor: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.04),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                      color: isDark ? Colors.white12 : Colors.black12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                      color: isDark ? Colors.white12 : Colors.black12),
                ),
              ),
              onChanged: (v) => _refresh(() => _chatQuery = v),
            ),
          ),
        ),
        if (searching)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('$matches match${matches == 1 ? '' : 'es'}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: matches > 0 ? Dt.accent : Theme.of(context).hintColor)),
          ),
        IconButton(
          tooltip: 'Close search',
          visualDensity: VisualDensity.compact,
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
