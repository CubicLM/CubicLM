part of 'chat_sidebar.dart';

extension _ChatSidebarTiles on _ChatSidebarState {
  Widget _sidebarTile(
      BuildContext context, ChatSession s, bool active, bool isDark) {
    return Dismissible(
      key: ValueKey(s.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: AppColors.error, size: 20),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            title: Text('chat_delete_chat_title'.tr,
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
            content: Text('chat_delete_chat_desc'.tr,
                style: GoogleFonts.plusJakartaSans(fontSize: 14)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('common_cancel'.tr,
                      style: GoogleFonts.plusJakartaSans(
                          color: AppColors.textMuted))),
              FilledButton(
                  style:
                      FilledButton.styleFrom(backgroundColor: AppColors.error),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text('common_delete'.tr,
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600))),
            ],
          ),
        );
      },
      onDismissed: (_) => _c.deleteChat(s.id),
      child: Material(
        color: active
            ? Theme.of(context).primaryColor.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            _c.openChat(s.id);
            Navigator.pop(context);
          },
          onLongPress: () => showChatActionsSheet(context, s, isDark),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: active
                      ? Theme.of(context).primaryColor.withValues(alpha: 0.12)
                      : (isDark ? AppColors.surfaceLight : Dt.pillMuted),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  s.pinned
                      ? Icons.push_pin_rounded
                      : (active
                          ? Icons.chat_bubble_rounded
                          : Icons.chat_bubble_outline_rounded),
                  size: 16,
                  color: s.pinned
                      ? Theme.of(context).primaryColor
                      : (active ? Theme.of(context).primaryColor : AppColors.textMuted),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimary
                                : Dt.textPrimary)),
                    const SizedBox(height: 2),
                    Text(fmtDate(s.updatedAt),
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_horiz_rounded,
                    size: 18,
                    color: AppColors.textMuted.withValues(alpha: 0.7)),
                tooltip: 'More',
                onSelected: (v) {
                  if (v == 'export') exportSession(context, s);
                  if (v == 'pin') _c.togglePin(s.id);
                  if (v == 'persona') showPersonaDialog(context, s, isDark);
                  if (v == 'archive') _c.toggleArchive(s.id);
                  if (v == 'hide') _c.toggleHidden(s.id);
                  if (v == 'lock') _c.toggleLocked(s.id);
                  if (v == 'label') showLabelDialog(context, s, isDark);
                  if (v == 'delete') _c.deleteChat(s.id);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'pin',
                    child: Row(children: [
                      Icon(
                        s.pinned
                            ? Icons.push_pin_outlined
                            : Icons.push_pin_rounded,
                        size: 16,
                        color: s.pinned ? AppColors.primary : null,
                      ),
                      const SizedBox(width: 10),
                      Text(s.pinned ? 'Unpin' : 'Pin to top',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'export',
                    child: Row(children: [
                      const Icon(LucideIcons.share2, size: 16),
                      const SizedBox(width: 10),
                      Text('Export',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'persona',
                    child: Row(children: [
                      Icon(LucideIcons.userCog,
                          size: 16,
                          color:
                              s.persona.isNotEmpty ? AppColors.primary : null),
                      const SizedBox(width: 10),
                      Text(
                          s.persona.isNotEmpty
                              ? 'Edit persona'
                              : 'Set persona…',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'archive',
                    child: Row(children: [
                      Icon(
                          s.archived
                              ? Icons.unarchive_outlined
                              : Icons.archive_outlined,
                          size: 16),
                      const SizedBox(width: 10),
                      Text(s.archived ? 'Unarchive' : 'Archive',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'hide',
                    child: Row(children: [
                      Icon(
                          s.hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 16),
                      const SizedBox(width: 10),
                      Text(s.hidden ? 'Unhide' : 'Hide',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'label',
                    child: Row(children: [
                      const Icon(LucideIcons.tag, size: 16),
                      const SizedBox(width: 10),
                      Text(s.label.isEmpty ? 'Set label…' : 'Label: ${s.label}',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'lock',
                    child: Row(children: [
                      Icon(
                          s.locked
                              ? Icons.lock_open_outlined
                              : Icons.lock_outline_rounded,
                          size: 16),
                      const SizedBox(width: 10),
                      Text(s.locked ? 'Unlock chat' : 'Lock chat',
                          style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(children: [
                      const Icon(Icons.delete_outline_rounded,
                          size: 16, color: AppColors.error),
                      const SizedBox(width: 10),
                      Text('common_delete'.tr,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.error)),
                    ]),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _projectTile(ChatProject p, bool isDark) {
    final active = _c.currentProjectId.value == p.id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _c.currentProjectId.value = active ? null : p.id;
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.briefcase,
                  size: 16,
                  color: active ? AppColors.primary : AppColors.textMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: isDark ? AppColors.textPrimary : Dt.textPrimary,
                  ),
                ),
              ),
              if (active)
                const Icon(LucideIcons.check,
                    size: 14, color: AppColors.primary),
              IconButton(
                icon: const Icon(LucideIcons.settings, size: 14),
                onPressed: () => _showProjectSettings(context, p, isDark),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }


  List<Widget> _buildDateGroup(String title, List<ChatSession> all, bool isDark) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final group = all.where((s) {
      if (s.folderId != null) return false;
      final date = DateTime(s.updatedAt.year, s.updatedAt.month, s.updatedAt.day);
      if (title == 'Today') return date == today;
      if (title == 'Yesterday') return date == yesterday;
      return date.isBefore(yesterday);
    }).toList();

    if (group.isEmpty) return [];

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        child: Text(title,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted.withValues(alpha: 0.5),
                letterSpacing: 0.5)),
      ),
      for (final s in group)
        _sidebarTile(context, s, _c.currentSessionId.value == s.id, isDark),
    ];
  }

  Widget _folderTile(
      BuildContext context, ChatFolder f, List<ChatSession> all, bool isDark) {
    final chats = all.where((s) => s.folderId == f.id).toList();
    if (chats.isEmpty) return const SizedBox.shrink();

    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: const Icon(LucideIcons.folder,
          size: 18, color: AppColors.textMuted),
      title: Text(f.name,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
      shape: const RoundedRectangleBorder(),
      children: chats
          .map((s) => _sidebarTile(
              context, s, _c.currentSessionId.value == s.id, isDark))
          .toList(),
    );
  }
}
