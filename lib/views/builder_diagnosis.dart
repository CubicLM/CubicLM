/// CubicWeb Builder — Preview diagnosis strip (below preview,
/// collapsible, per-project) + live progress pill.
part of 'agent_ide_view.dart';

extension _AgentIdeDiagnosis on _AgentIdeViewState {
  Widget _liveProgressPill(BuildContext context, bool isDark, String? status) {
    return Obx(() {
      final n = c.streamingFiles.length;
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          const SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          const _ThinkingDots(),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                status ??
                    (n > 0
                        ? 'Writing $n file${n == 1 ? '' : 's'}… preview updating live'
                        : 'AI is writing…'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Dt.accent)),
          ),
        ]),
      );
    });
  }

  /// Diagnosis strip pinned BELOW the preview (above the tools bar):
  /// collapsed to one summary line by default, tap the chevron to
  /// expand steps/actions. Auto-expands when blockers exist.
  Widget _previewDiagnosisCard(BuildContext context, bool isDark) {
    return Obx(() {
      if (!c.showPreviewDiagnostics.value) return const SizedBox.shrink();
      final steps = c.previewSteps.toList();
      final kind = c.previewKind.value;
      final blockers = c.previewIssues.where((i) => i.blocksPreview).toList();
      if (kind == ProjectKind.staticSite || steps.isEmpty) {
        return const SizedBox.shrink();
      }
      final decision = c.previewDecision.value;
      final pid = c.project.value?.id;
      if (_diagProjectId != pid) {
        _diagProjectId = pid;
        _diagOpen = null;
      }
      final expanded = _diagOpen ?? blockers.isNotEmpty;
      final okCount = steps.where((s) => s.state == 'ok').length;
      final deco = BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: blockers.isNotEmpty
                ? AppColors.error.withValues(alpha: 0.35)
                : Dt.accent.withValues(alpha: 0.3)),
      );
      final headerRow = Row(children: [
                Icon(
                    blockers.isNotEmpty
                        ? LucideIcons.alertTriangle
                        : LucideIcons.info,
                    size: 14,
                    color: blockers.isNotEmpty ? AppColors.error : Dt.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      '${projectKindLabel(kind)} detected · $okCount/${steps.length} ok${blockers.isNotEmpty ? ' · ${blockers.length} blocker(s)' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5, fontWeight: FontWeight.w800)),
                ),
                if (c.devServerStarting.value)
                  const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                IconButton(
                  tooltip: expanded ? 'Collapse details' : 'Show details',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: Icon(
                      expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronUp,
                      size: 16),
                  onPressed: () => _refresh(() => _diagOpen = !expanded),
                ),
      ]);
      if (!expanded) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: deco,
          child: headerRow,
        );
      }
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.all(12),
        decoration: deco,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: SingleChildScrollView(
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              headerRow,
              const SizedBox(height: 8),
              // Cap visible steps: the card lives below an Expanded preview,
              // an unbounded step list can squeeze it into overflow.
              for (final s in steps.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(children: [
                    Text(
                        s.state == 'ok'
                            ? '✓'
                            : s.state == 'fail'
                                ? '✗'
                                : '…',
                        style: GoogleFonts.firaCode(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: s.state == 'ok'
                                ? const Color(0xFF4ADE80)
                                : s.state == 'fail'
                                    ? AppColors.error
                                    : Theme.of(context).hintColor)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                          s.detail.isEmpty
                              ? s.label
                              : '${s.label} — ${s.detail}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              color: Theme.of(context).hintColor)),
                    ),
                  ]),
                ),
              if (steps.length > 6)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3, left: 20),
                  child: Text('+${steps.length - 6} more steps',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: Theme.of(context).hintColor)),
                ),
              if (blockers.isNotEmpty) ...[
                const SizedBox(height: 4),
                for (final b in blockers.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('• ${b.message}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: AppColors.error,
                            height: 1.35)),
                  ),
              ],
              if (decision != null && decision.actions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final a in decision.actions)
                    _diagnosisAction(context, a),
                  if (!decision.actions.contains('install-runtime') &&
                      steps.any((s) =>
                          s.state == 'fail' &&
                          s.detail.toLowerCase().contains('missing')))
                    ActionChip(
                      label: Text('Install runtime',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.white
                                  : Dt.textPrimary)),
                      avatar: const Icon(LucideIcons.download, size: 14),
                      onPressed: () => Get.to(() => const RuntimeSetupView(),
                          transition: Transition.rightToLeft,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic),
                      visualDensity: VisualDensity.compact,
                    ),
                  ActionChip(
                    label: Text('System Logs',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                    avatar: const Icon(LucideIcons.activity, size: 14),
                    onPressed: () => Get.to(() => const SystemLogsView(),
                        transition: Transition.rightToLeft,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic),
                    visualDensity: VisualDensity.compact,
                  ),
                ]),
              ],
              ],
            )),
          ),
        );
    });
  }

  Widget _diagnosisAction(BuildContext context, String action) {
    String label;
    IconData icon;
    VoidCallback? onTap;
    switch (action) {
      case 'start-dev-server':
        label = c.devServerUrl.value != null
            ? 'Restart dev server'
            : 'Start dev server';
        icon = LucideIcons.play;
        onTap = c.devServerStarting.value
            ? null
            : () => c.devServerUrl.value != null
                ? c.restartDevServer()
                : c.startDevServer();
      case 'validate-build':
        label = 'Validate build';
        icon = LucideIcons.wrench;
        onTap = c.validatingBuild.value ? null : () => c.validateBuild();
      case 'recheck-runtime':
        label = 'Recheck runtime';
        icon = LucideIcons.rotateCw;
        onTap = () => c.recheckRuntimeAndServe();
      case 'install-runtime':
        label = 'Install runtime';
        icon = LucideIcons.download;
        onTap = () => Get.to(() => const RuntimeSetupView(),
              transition: Transition.rightToLeft,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic);
      case 'use-cloud':
        label = 'Run in cloud';
        icon = LucideIcons.cloud;
        onTap = () => c.useCloudFallback();
      case 'export-zip':
        label = 'Export ZIP';
        icon = LucideIcons.packageOpen;
        onTap = () => c.exportZip();
      case 'fix-issues':
        label = 'Ask AI to Fix';
        icon = LucideIcons.wand2;
        onTap = () => c.fixPreviewIssues();
      case 'open-terminal':
        label = 'Terminal';
        icon = LucideIcons.terminal;
        onTap = () => setState(() => _tab = 'preview');
      default:
        return const SizedBox.shrink();
    }
    return ActionChip(
      label: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: onTap == null
                  ? Theme.of(context).hintColor
                  : (Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Dt.textPrimary))),
      avatar: Icon(icon, size: 14),
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
    );
  }





}
