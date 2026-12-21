part of 'agent_workspace_view.dart';

extension _AgentWorkspaceDiffs on _AgentWorkspaceViewState {
  Widget _changedFilesPane(BuildContext context, bool isDark) {
    return Obx(() {
      final files = controller.changedFiles.toList();
      final cpId = controller.checkpointId.value;
      return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.fileDiff, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Changed files',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5, fontWeight: FontWeight.w800)),
                const Spacer(),
                Wrap(
                  spacing: 6,
                  children: [
                    if (files.isNotEmpty)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.undoAll(),
                        child: const Text('Undo all',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    if (files.isNotEmpty)
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: Dt.accent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.acceptAll(),
                        child: const Text('Accept all',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    if (cpId != null)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 0)),
                        onPressed: controller.running.value
                            ? null
                            : () => controller.rollbackCheckpoint(),
                        child: const Text('Rollback',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (files.isEmpty && cpId == null)
              Text('No changes yet.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor))
            else if (files.isEmpty)
              Text('Working tree matches the checkpoint baseline.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor)),
            for (final f in files) _diffFileCard(context, f, isDark),
          ],
        ),
      );
    });
  }

  Widget _diffFileCard(BuildContext context, String filePath, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<List<DiffLine>>(
            key: ValueKey('diff-$filePath-${controller.changedFiles.length}'),
            future: _computeDiff(controller, filePath),
            builder: (_, snap) {
              final diffLines = snap.data;
              if (diffLines == null || diffLines.isEmpty) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.grey.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(_fileIconFor(filePath),
                          size: 14, color: Theme.of(context).hintColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(filePath,
                            style: GoogleFonts.firaCode(fontSize: 11.5)),
                      ),
                    ],
                  ),
                );
              }
              return DiffViewer(filePath: filePath, lines: diffLines);
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                icon: const Icon(LucideIcons.maximize2, size: 13),
                label: const Text('Full diff', style: TextStyle(fontSize: 12)),
                onPressed: () async {
                  final lines = await _computeDiff(controller, filePath);
                  if (!context.mounted) return;
                  await showDiffDialog(context,
                      filePath: filePath, lines: lines);
                },
              ),
              TextButton(
                onPressed: controller.running.value
                    ? null
                    : () => controller.undoFile(filePath),
                child: const Text('Undo', style: TextStyle(fontSize: 12)),
              ),
              TextButton(
                onPressed: controller.running.value
                    ? null
                    : () => controller.acceptFile(filePath),
                child: const Text('Accept', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<List<DiffLine>> _computeDiff(
      AgentRunnerController c, String filePath) async {
    try {
      final ws = Get.find<AgentWorkspaceService>();
      final cpId = c.checkpointId.value;
      final pid = c.projectId.value;
      if (cpId == null || pid == null) return const [];
      final oldBytes = await ws.readCheckpointFile(pid, cpId, filePath);
      final oldContent =
          oldBytes != null ? String.fromCharCodes(oldBytes) : '';
      final newContent = await ws.readFile(pid, filePath) ?? '';
      return buildDiffLines(oldContent, newContent);
    } catch (_) {
      return const [];
    }
  }
}
