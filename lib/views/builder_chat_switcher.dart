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
