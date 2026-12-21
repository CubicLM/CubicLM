part of 'agent_workspace_view.dart';

extension _AgentWorkspaceCards on _AgentWorkspaceViewState {
  Widget _checkpointCard(BuildContext context, bool isDark) {
    if (controller.projectId.value == null) return const SizedBox.shrink();
    return Obx(() {
      final list = controller.checkpoints.toList();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.history, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Checkpoints',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('${list.length}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Theme.of(context).hintColor)),
              ],
            ),
            const SizedBox(height: 6),
            if (list.isEmpty)
              Text('None yet — one is saved before every agent run.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: Theme.of(context).hintColor)),
            for (final cp in list.take(8))
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.save_outlined, size: 15),
                title: Text(
                  cp.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${DateTime.fromMillisecondsSinceEpoch(cp.timestampMs).toString().substring(0, 16)} · ${cp.fileCount} files',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10, color: Theme.of(context).hintColor),
                ),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Restore',
                    icon: const Icon(Icons.restore_rounded,
                        size: 16, color: Dt.accent),
                    onPressed: controller.running.value
                        ? null
                        : () => controller.restoreCheckpoint(cp.id),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 15, color: Colors.red.withValues(alpha: 0.8)),
                    onPressed: controller.running.value
                        ? null
                        : () => controller.deleteCheckpoint(cp.id),
                  ),
                ]),
              ),
          ],
        ),
      );
    });
  }

  Widget _watcherCard(BuildContext context, bool isDark) {
    return Obx(() {
      // Watching itself is started from initState/project switch (not here)
      // so narrow layouts without a sidebar get live reloads too.
      controller.projectId.value;
      final watcher = Get.find<FileWatcherController>();
      final changes = watcher.recentChanges.toList();
      if (changes.isEmpty) return const SizedBox.shrink();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.activity, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('File changes',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                GestureDetector(
                  onTap: () => watcher.clearChanges(),
                  child: Icon(Icons.close_rounded,
                      size: 14, color: Theme.of(context).hintColor),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final c in changes.take(6))
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  switch (c.kind) {
                    FileChangeKind.added =>
                      Icons.add_circle_outline_rounded,
                    FileChangeKind.modified => Icons.edit_rounded,
                    FileChangeKind.removed =>
                      Icons.remove_circle_outline_rounded,
                  },
                  size: 14,
                  color: switch (c.kind) {
                    FileChangeKind.added => Colors.green,
                    FileChangeKind.modified => Dt.accent,
                    FileChangeKind.removed => Colors.red,
                  },
                ),
                title: Text(
                  c.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(fontSize: 11),
                ),
              ),
          ],
        ),
      );
    });
  }

  /// Start/stop the shared watcher when the project changes. Safe when the
  /// controller or service is not registered (fresh install / tests).
  void _syncWatcher(String? pid) {
    try {
      if (!Get.isRegistered<FileWatcherController>()) return;
      final watcher = Get.find<FileWatcherController>();
      if (pid == null || pid.isEmpty) {
        _watchedPid = null;
        if (watcher.isWatching.value) watcher.stopWatching();
        return;
      }
      if (_watchedPid == pid && watcher.isWatching.value) return;
      _watchedPid = pid;
      if (!Get.isRegistered<AgentWorkspaceService>()) return;
      final ws = Get.find<AgentWorkspaceService>();
      ws.dirFor(pid).then((dir) {
        if (_watchedPid != pid) return; // switched again meanwhile
        if (dir.existsSync()) watcher.startWatching(dir.path);
      });
    } catch (_) {}
  }

  BoxDecoration _cardBox(BuildContext context, bool isDark) => BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.grey.withValues(alpha: 0.25),
        ),
      );
}
