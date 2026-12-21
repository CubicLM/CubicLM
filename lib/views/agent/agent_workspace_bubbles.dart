part of 'agent_workspace_view.dart';

extension _AgentWorkspaceBubbles on _AgentWorkspaceViewState {
  /// One transcript block per meaningful event. toolStarted folds into
  /// its toolCompleted card; toolCompleted without a prior start (cloud
  /// mode surfaces both) still renders.
  Widget _eventBlock(BuildContext context, int index, AgentEvent e,
      int todoCount, bool isDark) {
    switch (e.kind) {
      case AgentEventKind.user:
        return _userCard(context, e.text, isDark);
      case AgentEventKind.text:
        return _assistantCard(context, e.text, isDark);
      case AgentEventKind.reasoning:
        return _reasoningCard(context, index, e.text, isDark);
      case AgentEventKind.toolStarted:
        final next = index + 1 < controller.events.length
            ? controller.events[index + 1]
            : null;
        if (next != null && next.kind == AgentEventKind.toolCompleted) {
          return const SizedBox.shrink(); // folded into the completion card
        }
        return _toolCard(context, index, e.toolName, e.argsPreview,
            running: true, isDark: isDark);
      case AgentEventKind.toolCompleted:
        return _toolCard(context, index, e.toolName, e.argsPreview,
            running: false,
            success: e.success,
            output: e.output,
            outputChars: e.outputChars,
            isDark: isDark);
      case AgentEventKind.checkpoint:
        return _checkpointChip(context, isDark);
      case AgentEventKind.complete:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                e.maxIterations ? Icons.error_outline : Icons.check_circle,
                size: 14,
                color: e.maxIterations
                    ? AppColors.warning
                    : Colors.green.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  e.maxIterations
                      ? 'Stopped at the iteration limit — continue to finish remaining steps.'
                      : 'Done.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Theme.of(context).hintColor),
                ),
              ),
              if (e.maxIterations)
                Obx(() => TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 15),
                      label: const Text('Continue',
                          style: TextStyle(fontSize: 11.5)),
                      onPressed: controller.running.value
                          ? null
                          : () => controller.continueRun(),
                    )),
            ],
          ),
        );
      case AgentEventKind.error:
        return _errorCard(context, e.text, isDark);
      case AgentEventKind.cancelled:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.stop_circle_outlined,
                  size: 14, color: Colors.red),
              const SizedBox(width: 8),
              Text('Cancelled.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Theme.of(context).hintColor)),
            ],
          ),
        );
    }
  }

  Widget _assistantCard(BuildContext context, String text, bool isDark) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 860),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.withValues(alpha: 0.25),
          ),
        ),
        child: MarkdownBody(
          data: text,
          selectable: true,
          styleSheet: MarkdownStyleSheet(
            p: GoogleFonts.plusJakartaSans(
                fontSize: 13, height: 1.5, color: _textColor(context, isDark)),
            h1: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _textColor(context, isDark)),
            h2: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _textColor(context, isDark)),
            h3: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _textColor(context, isDark)),
            code: GoogleFonts.firaCode(
                fontSize: 11.5,
                backgroundColor:
                    isDark ? Colors.white10 : Colors.grey.shade200),
            codeblockDecoration: BoxDecoration(
              color: isDark ? const Color(0xFF111116) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            listBullet: GoogleFonts.plusJakartaSans(
                fontSize: 13, color: _textColor(context, isDark)),
          ),
        ),
      ),
    );
  }

  Color _textColor(BuildContext context, bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.92) : const Color(0xFF1F2430);

  Widget _userCard(BuildContext context, String text, bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: const BoxConstraints(maxWidth: 640),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: isDark ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
        ),
        child: SelectableText(
          text,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: _textColor(context, isDark)),
        ),
      ),
    );
  }

  Widget _reasoningCard(
      BuildContext context, int index, String text, bool isDark) {
    final open = _expandedReasoning.contains(index);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.purple.withValues(alpha: 0.25)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: open,
          onExpansionChanged: (v) => v
              ? _expandedReasoning.add(index)
              : _expandedReasoning.remove(index),
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          leading: Icon(Icons.psychology_outlined,
              size: 16, color: Colors.purple.withValues(alpha: 0.8)),
          title: Text('Thinking',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, fontWeight: FontWeight.w700)),
          children: [
            SelectableText(
              text,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  height: 1.5,
                  color: Theme.of(context).hintColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolCard(
    BuildContext context,
    int index,
    String tool,
    String args, {
    required bool running,
    bool success = true,
    String output = '',
    int outputChars = 0,
    required bool isDark,
  }) {
    final open = _expandedTools.contains(index);
    final hasOutput = !running && output.trim().isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: running
              ? Dt.accent.withValues(alpha: 0.4)
              : (success
                  ? Colors.green.withValues(alpha: 0.25)
                  : Colors.red.withValues(alpha: 0.35)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: hasOutput
                ? () => open
                    ? _expandedTools.remove(index)
                    : _expandedTools.add(index)
                : null,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  if (running)
                    const SizedBox(
                      width: 13,
                      height: 13,
                      child:
                          CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      success
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      size: 15,
                      color: success ? Colors.green : Colors.red,
                    ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: tool,
                            style: GoogleFonts.firaCode(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Dt.accent),
                          ),
                          if (args.isNotEmpty)
                            TextSpan(
                              text: '  ${args.length > 60 ? '${args.substring(0, 60)}…' : args}',
                              style: GoogleFonts.firaCode(
                                  fontSize: 11,
                                  color: Theme.of(context).hintColor),
                            ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (outputChars > 0 && !hasOutput)
                    Text('${outputChars}ch',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: Theme.of(context).hintColor)),
                  if (hasOutput)
                    Icon(
                      open
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                      color: Theme.of(context).hintColor,
                    ),
                ],
              ),
            ),
          ),
          if (hasOutput && open)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF111116)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                output,
                style: GoogleFonts.firaCode(
                    fontSize: 11,
                    height: 1.45,
                    color: _textColor(context, isDark)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _checkpointChip(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(Icons.save_outlined,
              size: 13, color: Colors.orange.withValues(alpha: 0.9)),
          const SizedBox(width: 8),
          Text('Checkpoint saved — you can roll back from the sidebar.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ],
      ),
    );
  }

  Widget _errorCard(BuildContext context, String message, bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 16, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              message,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  height: 1.45,
                  color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todoRow(BuildContext context, TodoItem t, int index, bool isDark) {
    final done = t.status == 'completed';
    final active = t.status == 'in_progress';
    return InkWell(
      onTap: () => controller.toggleTodo(index),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              done
                  ? Icons.check_circle_rounded
                  : active
                      ? Icons.play_circle_rounded
                      : Icons.circle_outlined,
              size: 15,
              color: done
                  ? Colors.green
                  : active
                      ? Dt.accent
                      : Theme.of(context).hintColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.content,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  height: 1.4,
                  decoration:
                      done ? TextDecoration.lineThrough : null,
                  color: active ? Dt.accent : _textColor(context, isDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Changed files strip (narrow screens; full pane in Files tab) ──

  Widget _changedFilesStrip(BuildContext context, bool isDark) {
    return Obx(() {
      final files = controller.changedFiles.toList();
      if (files.isEmpty) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.fileDiff, size: 14, color: Dt.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${files.length} changed file${files.length == 1 ? '' : 's'} — review in Files tab',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: Dt.accent),
              ),
            ),
            IconButton(
              tooltip: 'Commit changes (auto message)',
              icon: const Icon(Icons.commit_rounded,
                  size: 18, color: Dt.accent),
              visualDensity: VisualDensity.compact,
              onPressed: controller.running.value
                  ? null
                  : () => controller.commitChanges(),
            ),
            TextButton(
              onPressed: controller.running.value
                  ? null
                  : () => controller.acceptAll(),
              child: const Text('Accept all'),
            ),
          ],
        ),
      );
    });
  }

  // ── Composer ─────────────────────────────────────────────────────

}
