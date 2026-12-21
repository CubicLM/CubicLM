part of 'agent_workspace_view.dart';

extension _AgentWorkspaceSwitcher on _AgentWorkspaceViewState {
  void _openChatSwitcher(BuildContext context, AgentRunnerController c,
      TextEditingController input) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Obx(() {
          final list = c.chats.toList();
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              ListTile(
                leading: const Icon(Icons.add_comment_outlined),
                title: const Text('New chat'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  c.newChat();
                  input.clear();
                },
              ),
              const Divider(height: 8),
              if (list.isEmpty)
                const ListTile(title: Text('No chats yet.')),
              for (final chat in list)
                ListTile(
                  selected: chat.id == c.activeChatId.value,
                  leading:
                      const Icon(Icons.chat_bubble_outline_rounded),
                  title: Text(
                    chat.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Text(
                    _chatSubtitle(chat),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 11),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete chat',
                    icon: const Icon(Icons.delete_outline_rounded,
                        size: 18),
                    onPressed: () => c.deleteChat(chat.id),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    c.selectChat(chat.id);
                    input.text = c.prompt.value;
                  },
                ),
            ],
          );
        }),
      ),
    );
  }

  String _chatSubtitle(AgentChat chat) {
    final dt = DateTime.fromMillisecondsSinceEpoch(
        chat.updatedMs == 0 ? 0 : chat.updatedMs);
    final when =
        '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    final preview = chat.prompt.trim().split('\n').first.trim();
    return preview.isEmpty ? when : '$when · $preview';
  }
}
