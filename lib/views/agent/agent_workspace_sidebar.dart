part of 'agent_workspace_view.dart';

extension _AgentWorkspaceSidebar on _AgentWorkspaceViewState {
  Widget _sidebar(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _projectCard(context, isDark),
          const SizedBox(height: 12),
          _checkpointCard(context, isDark),
          const SizedBox(height: 12),
          _watcherCard(context, isDark),
        ],
      ),
    );
  }

  Widget _projectCard(BuildContext context, bool isDark) {
    final ws = Get.find<AgentWorkspaceService>();
    return Obx(() {
      final projects = ws.projects.toList();
      final pid = controller.projectId.value;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.folderOpen, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Project',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (controller.importing.value)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (pid != null && !controller.running.value)
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(LucideIcons.moreVertical, size: 15),
                    tooltip: 'Project actions',
                    onSelected: (v) async {
                      if (v == 'rename') {
                        await _showRenameProjectDialog(context);
                      } else if (v == 'fork') {
                        await controller.forkCurrentProject();
                      } else if (v == 'delete') {
                        await _showDeleteProjectDialog(context);
                      } else if (v == 'checkpoints') {
                        _showMobileCheckpointsSheet(context, isDark);
                      }
                    },
                    itemBuilder: (_) => [
                      if (!isWide)
                        const PopupMenuItem(
                          value: 'checkpoints',
                          child: Text('Checkpoints & changes',
                              style: TextStyle(fontSize: 13)),
                        ),
                      const PopupMenuItem(
                        value: 'rename',
                        child: Text('Rename project',
                            style: TextStyle(fontSize: 13)),
                      ),
                      const PopupMenuItem(
                        value: 'fork',
                        child: Text('Fork project',
                            style: TextStyle(fontSize: 13)),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete project',
                            style: TextStyle(fontSize: 13, color: Colors.red)),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              key: ValueKey('proj-dd-$pid-${projects.length}'),
              initialValue: pid,
              isDense: true,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'File tools jail here',
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('No project (Q&A only)')),
                for (final p in projects)
                  DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: controller.running.value
                  ? null
                  : (v) => controller.selectProject(v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(LucideIcons.plus, size: 14),
                    label: const Text('New', style: TextStyle(fontSize: 12)),
                    onPressed: controller.importing.value ||
                            controller.running.value
                        ? null
                        : () => _showNewProjectDialog(context),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(Icons.folder_open_rounded, size: 15),
                    label: const Text('Import', style: TextStyle(fontSize: 12)),
                    onPressed: controller.importing.value ||
                            controller.running.value
                        ? null
                        : () => controller.importFolder(),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: const Text('Rescan', style: TextStyle(fontSize: 12)),
                    onPressed: () => controller.refreshFiles(),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

}
